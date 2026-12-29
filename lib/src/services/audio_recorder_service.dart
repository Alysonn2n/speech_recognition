import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import '../config/record_config.dart';

class AudioRecorderService {
  AudioRecorderService({this.config = transcriptionRecordConfig});

  final RecordConfig config;

  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;

  bool get isRecording => _isRecording;

  int get sampleRate => config.sampleRate;

  Future<bool> hasPermission() => _recorder.hasPermission();

  Future<Stream<Uint8List>> start() async {
    if (_isRecording) {
      throw StateError('AudioRecorderService is already recording');
    }
    final stream = await _recorder.startStream(config);
    _isRecording = true;
    return stream;
  }

  Future<void> stop() async {
    if (!_isRecording) return;
    _isRecording = false;
    await _recorder.stop();
  }

  Future<void> dispose() async {
    await stop();
    await _recorder.dispose();
  }
}
