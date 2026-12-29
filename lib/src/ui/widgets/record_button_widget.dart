import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../services/recorder_service.dart';

class CustomRecordingButton extends StatefulWidget {
  const CustomRecordingButton({
    super.key,
    required this.service,
    required this.onTranscription,
    this.onError,
  });

  final RecorderService service;
  final ValueChanged<String> onTranscription;
  final ValueChanged<Object>? onError;

  @override
  State<CustomRecordingButton> createState() => _CustomRecordingButtonState();
}

class _CustomRecordingButtonState extends State<CustomRecordingButton> {
  StreamSubscription<String>? _subscription;
  bool _busy = false;

  bool get _isRecording => widget.service.isRecording;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(CustomRecordingButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service) {
      _subscription?.cancel();
      _subscribe();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _subscribe() {
    _subscription = widget.service.transcriptions.listen(
      widget.onTranscription,
      onError: (Object e) => widget.onError?.call(e),
    );
  }

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_isRecording) {
        await widget.service.stop();
      } else {
        final started = await widget.service.start();
        if (!started) widget.onError?.call('Microphone permission denied');
      }
    } catch (e) {
      widget.onError?.call(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRecording = _isRecording;
    return AnimatedContainer(
      height: 100,
      width: 100,
      duration: const Duration(milliseconds: 300),
      padding: EdgeInsets.all(isRecording ? 25 : 15),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.blue, width: isRecording ? 8 : 3),
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 70,
        width: 70,
        decoration: BoxDecoration(
          color: _busy ? Colors.blueGrey : Colors.blue,
          shape: isRecording ? BoxShape.rectangle : BoxShape.circle,
        ),
        child: MaterialButton(
          onPressed: _busy ? null : _toggle,
          shape: const CircleBorder(),
          child: const SizedBox.shrink(),
        ),
      ),
    );
  }
}
