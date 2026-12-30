import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/recorder_service.dart';
import '../utils/request_permissions.dart';
import 'record_task_handler.dart';
import 'record_task_messages.dart';

class RecordTaskController extends ChangeNotifier {
  RecordTaskController({this.language = defaultLanguage});

  final String language;

  static const _serviceId = 256;

  final StreamController<String> _transcriptions =
      StreamController<String>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  RecorderService? _service;
  StreamSubscription<String>? _subscription;

  bool _isRecording = false;
  bool _isBusy = false;
  bool _initialized = false;

  bool get isRecording => _isRecording;
  bool get isBusy => _isBusy;
  Stream<String> get transcriptions => _transcriptions.stream;
  Stream<Object> get errors => _errors.stream;

  bool get _usesForegroundTask => Platform.isAndroid;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (_usesForegroundTask) {
      FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'record_task',
          channelName: 'Gravação em segundo plano',
          channelDescription: 'Mostrada enquanto o app grava e transcreve.',
          onlyAlertOnce: true,
        ),
        iosNotificationOptions: const IOSNotificationOptions(),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.nothing(),
          allowWakeLock: true,
          allowAutoRestart: false,
        ),
      );
      FlutterForegroundTask.addTaskDataCallback(_onTaskData);
      _setRecording(await FlutterForegroundTask.isRunningService);
    } else {
      final service = RecorderService(language: language);
      _service = service;
      _subscription = service.transcriptions.listen(
        _transcriptions.add,
        onError: _errors.add,
      );
      unawaited(service.initialize());
    }
  }

  Future<void> start() => _runBusy(() async {
    await initialize();
    if (!await _ensurePermissions()) {
      _errors.add('Microphone permission denied');
      return;
    }

    if (_usesForegroundTask) {
      await FlutterForegroundTask.saveData(
        key: languageDataKey,
        value: language,
      );
      final result = await FlutterForegroundTask.startService(
        serviceId: _serviceId,
        serviceTypes: [ForegroundServiceTypes.microphone],
        notificationTitle: 'Gravando',
        notificationText: 'Toque para abrir o app',
        callback: startRecordTask,
      );
      if (result is ServiceRequestFailure) {
        _errors.add(result.error);
        return;
      }
      _setRecording(true);
    } else {
      final started = await _service!.start();
      if (!started) {
        _errors.add('Microphone permission denied');
        return;
      }
      _setRecording(true);
    }
  });

  Future<void> stop() => _runBusy(() async {
    if (_usesForegroundTask) {
      final result = await FlutterForegroundTask.stopService();
      if (result is ServiceRequestFailure) _errors.add(result.error);
    } else {
      await _service?.stop();
    }
    _setRecording(false);
  });

  Future<void> toggle() => _isRecording ? stop() : start();

  @override
  void dispose() {
    if (_usesForegroundTask) {
      FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    }
    _subscription?.cancel();
    _service?.dispose();
    _transcriptions.close();
    _errors.close();
    super.dispose();
  }

  Future<bool> _ensurePermissions() async {
    listenForPermissions();
    if (_usesForegroundTask) {
      final notification =
          await FlutterForegroundTask.checkNotificationPermission();
      if (notification != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
    }
    return true;
  }

  void _onTaskData(Object data) {
    if (data is! Map) return;
    final value = data[RecordTaskMessage.valueKey];
    switch (data[RecordTaskMessage.typeKey]) {
      case RecordTaskMessage.transcriptionType:
        if (value is String) _transcriptions.add(value);
      case RecordTaskMessage.errorType:
        _errors.add(value ?? 'Unknown error');
        _setRecording(false);
    }
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    if (_isBusy) return;
    _isBusy = true;
    notifyListeners();
    try {
      await action();
    } catch (error) {
      _errors.add(error);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  void _setRecording(bool value) {
    if (_isRecording == value) return;
    _isRecording = value;
    notifyListeners();
  }
}
