import 'dart:async';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../services/recorder_service.dart';
import 'record_task_messages.dart';

@pragma('vm:entry-point')
void startRecordTask() {
  FlutterForegroundTask.setTaskHandler(RecordTaskHandler());
}

class RecordTaskHandler extends TaskHandler {
  RecorderService? _service;
  StreamSubscription<String>? _subscription;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    final language =
        await FlutterForegroundTask.getData<String>(key: languageDataKey) ??
        defaultLanguage;
    final service = RecorderService(language: language);
    _service = service;

    _subscription = service.transcriptions.listen(
      (text) => FlutterForegroundTask.sendDataToMain(
        RecordTaskMessage.transcription(text),
      ),
      onError: (Object error) =>
          FlutterForegroundTask.sendDataToMain(RecordTaskMessage.error(error)),
    );

    try {
      final started = await service.start();
      if (!started) {
        FlutterForegroundTask.sendDataToMain(
          RecordTaskMessage.error('Microphone permission denied'),
        );
        await FlutterForegroundTask.stopService();
      }
    } catch (error) {
      FlutterForegroundTask.sendDataToMain(RecordTaskMessage.error(error));
      await FlutterForegroundTask.stopService();
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _service?.stop();
    await _subscription?.cancel();
    await _service?.dispose();
    _subscription = null;
    _service = null;
  }

  @override
  void onNotificationPressed() {
    FlutterForegroundTask.launchApp();
  }
}
