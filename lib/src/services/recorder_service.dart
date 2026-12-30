import 'dart:async';
import 'dart:typed_data';

import 'audio_recorder_service.dart';
import 'speech_recognition_service.dart';

class RecorderService {
  RecorderService({
    String language = 'en',
    AudioRecorderService? recorder,
    SpeechRecognitionService? recognizer,
  }) : this._(recorder ?? AudioRecorderService(), recognizer, language);

  RecorderService._(
    AudioRecorderService recorder,
    SpeechRecognitionService? recognizer,
    String language,
  ) : _recorder = recorder,
      _recognizer =
          recognizer ??
          SpeechRecognitionService(
            language: language,
            sampleRate: recorder.sampleRate,
          );

  final AudioRecorderService _recorder;
  final SpeechRecognitionService _recognizer;

  StreamSubscription<Uint8List>? _audioSubscription;

  Stream<String> get transcriptions => _recognizer.transcriptions;

  bool get isRecording => _recorder.isRecording;

  Future<void> initialize() => _recognizer.initialize();

  Future<bool> start() async {
    if (_recorder.isRecording) return true;
    if (!await _recorder.hasPermission()) return false;
    await _recognizer.initialize();

    final audio = await _recorder.start();
    _audioSubscription = audio.listen(_recognizer.acceptAudio);
    return true;
  }

  Future<void> stop() async {
    if (!_recorder.isRecording) return;
    await _recorder.stop();
    await _audioSubscription?.cancel();
    _audioSubscription = null;
    await _recognizer.flush();
  }

  Future<void> dispose() async {
    await stop();
    await _recorder.dispose();
    await _recognizer.dispose();
  }
}
