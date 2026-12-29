import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:speech_flutter/src/services/recorder_service.dart';
import 'package:speech_flutter/src/ui/widgets/record_button_widget.dart';

class RecordWidget extends StatefulWidget {
  const RecordWidget({super.key});

  @override
  State<RecordWidget> createState() => _RecordingWaveWidgetState();

}

class _RecordingWaveWidgetState extends State<RecordWidget> {
  final RecorderService _recordService = RecorderService();
  final List<double> _heights = [0.05, 0.07, 0.1, 0.07, 0.05];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _recordService.initialize();
    _startAnimating();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recordService.dispose();
    super.dispose();
  }

  void _startAnimating() {
    _timer = Timer.periodic(const Duration(milliseconds: 150), (timer) {
      setState(() {
        // This is a simple way to rotate the list, creating a wave effect.
        _heights.add(_heights.removeAt(0));
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: _heights.map((height) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 20,
                height: MediaQuery.sizeOf(context).height * height,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: Colors.blue,
                  borderRadius: BorderRadius.circular(50),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 24),
        CustomRecordingButton(
          service: _recordService,
          onTranscription: onTranscription,
        ),
      ],
    );
  }

  void onTranscription(String message) {
    debugPrint(message);
  }
}