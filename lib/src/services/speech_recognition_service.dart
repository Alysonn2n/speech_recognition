import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

class SpeechRecognitionService {
  SpeechRecognitionService({this.language = 'en', this.sampleRate = 16000});

  final String language;
  final int sampleRate;

  static const _modelAssets = [
    'silero_vad.onnx',
    'tiny-encoder.int8.onnx',
    'tiny-decoder.int8.onnx',
    'tiny-tokens.txt',
  ];

  final StreamController<String> _transcriptions =
      StreamController<String>.broadcast();

  SendPort? _workerPort;
  ReceivePort? _fromWorker;
  Future<void>? _initializing;
  final List<Completer<void>> _pendingFlushes = [];

  Stream<String> get transcriptions => _transcriptions.stream;

  Future<void> initialize() => _initializing ??= _initialize();

  void acceptAudio(Uint8List pcm16) {
    final port = _workerPort;
    if (port == null) {
      throw StateError('Call initialize() before acceptAudio()');
    }
    port.send(TransferableTypedData.fromList([pcm16]));
  }

  Future<void> flush() {
    final port = _workerPort;
    if (port == null) return Future.value();
    final done = Completer<void>();
    _pendingFlushes.add(done);
    port.send(_flush);
    return done.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        _pendingFlushes.remove(done);
      },
    );
  }

  Future<void> dispose() async {
    _workerPort?.send(_close);
    _workerPort = null;
    _fromWorker?.close();
    for (final pending in _pendingFlushes) {
      if (!pending.isCompleted) pending.complete();
    }
    _pendingFlushes.clear();
    await _transcriptions.close();
  }

  Future<void> _initialize() async {
    final modelDir = await _copyModelsToDisk();

    final fromWorker = ReceivePort();
    _fromWorker = fromWorker;
    final ready = Completer<SendPort>();

    fromWorker.listen((message) {
      if (message is SendPort) {
        ready.complete(message);
      } else if (message is String && message.isNotEmpty) {
        _transcriptions.add(message);
      } else if (message is List && message.first == _flushed) {
        if (_pendingFlushes.isNotEmpty) _pendingFlushes.removeAt(0).complete();
      } else if (message is List && message.first == _error) {
        final error = StateError(message[1] as String);
        if (!ready.isCompleted) {
          ready.completeError(error);
        } else {
          _transcriptions.addError(error);
        }
      }
    });

    await Isolate.spawn(
      _recognitionWorker,
      _WorkerArgs(fromWorker.sendPort, modelDir, language, sampleRate),
    );
    _workerPort = await ready.future;
  }

  Future<String> _copyModelsToDisk() async {
    final dir = Directory(
      '${(await getApplicationSupportDirectory()).path}/models',
    );
    await dir.create(recursive: true);
    for (final name in _modelAssets) {
      final file = File('${dir.path}/$name');
      if (await file.exists()) continue;
      final data = await rootBundle.load('assets/models/$name');
      await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
    }
    return dir.path;
  }
}

const _flush = 'flush';
const _close = 'close';
const _flushed = 'flushed';
const _error = 'error';

class _WorkerArgs {
  const _WorkerArgs(this.toMain, this.modelDir, this.language, this.sampleRate);

  final SendPort toMain;
  final String modelDir;
  final String language;
  final int sampleRate;
}

void _recognitionWorker(_WorkerArgs args) {
  final toMain = args.toMain;
  final modelDir = args.modelDir;
  final sampleRate = args.sampleRate;

  late final sherpa.VoiceActivityDetector vad;
  late final sherpa.OfflineRecognizer recognizer;
  try {
    sherpa.initBindings();
    vad = sherpa.VoiceActivityDetector(
      config: sherpa.VadModelConfig(
        sileroVad: sherpa.SileroVadModelConfig(
          model: '$modelDir/silero_vad.onnx',
          minSilenceDuration: 0.5,
          maxSpeechDuration: 8,
        ),
        sampleRate: sampleRate,
        debug: false,
      ),
      bufferSizeInSeconds: 30,
    );
    recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        model: sherpa.OfflineModelConfig(
          whisper: sherpa.OfflineWhisperModelConfig(
            encoder: '$modelDir/tiny-encoder.int8.onnx',
            decoder: '$modelDir/tiny-decoder.int8.onnx',
            language: args.language,
            task: 'transcribe',
          ),
          tokens: '$modelDir/tiny-tokens.txt',
          numThreads: 2,
          debug: false,
        ),
      ),
    );
  } catch (e) {
    toMain.send([_error, 'Failed to load speech models: $e']);
    return;
  }

  const windowSize = 512;
  var pending = Float32List(0);

  void transcribeReadySegments() {
    while (!vad.isEmpty()) {
      final segment = vad.front();
      final wavPath =
          '$modelDir/segment_${DateTime.now().millisecondsSinceEpoch}.wav';
      sherpa.writeWave(
        filename: wavPath,
        samples: segment.samples,
        sampleRate: sampleRate,
      );
      debugPrint(
        'SEGMENT_DEBUG ${(segment.samples.length / sampleRate).toStringAsFixed(1)}s -> $wavPath',
      );
      final stream = recognizer.createStream();
      stream.acceptWaveform(samples: segment.samples, sampleRate: sampleRate);
      recognizer.decode(stream);
      final text = recognizer.getResult(stream).text.trim();
      stream.free();
      vad.pop();
      debugPrint('SEGMENT_DEBUG text: "$text"');
      if (text.isNotEmpty) toMain.send(text);
    }
  }

  final fromMain = ReceivePort();
  toMain.send(fromMain.sendPort);

  fromMain.listen((message) {
    if (message is TransferableTypedData) {
      final samples = _pcm16ToFloat32(message.materialize().asUint8List());
      final buffer = Float32List(pending.length + samples.length)
        ..setAll(0, pending)
        ..setAll(pending.length, samples);

      var offset = 0;
      while (offset + windowSize <= buffer.length) {
        vad.acceptWaveform(
          Float32List.sublistView(buffer, offset, offset + windowSize),
        );
        offset += windowSize;
      }
      pending = Float32List.fromList(Float32List.sublistView(buffer, offset));
      transcribeReadySegments();
    } else if (message == _flush) {
      vad.flush();
      transcribeReadySegments();
      vad.reset();
      pending = Float32List(0);
      toMain.send([_flushed]);
    } else if (message == _close) {
      vad.free();
      recognizer.free();
      fromMain.close();
      Isolate.exit();
    }
  });
}

Float32List _pcm16ToFloat32(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final samples = Float32List(bytes.length ~/ 2);
  for (var i = 0; i < samples.length; i++) {
    samples[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
  }
  return samples;
}
