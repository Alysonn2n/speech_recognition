import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../task/record_task_controller.dart';
import '../ui/widgets/record_button_widget.dart';

class RecordView extends StatefulWidget {
  const RecordView({super.key, required this.controller});

  final RecordTaskController controller;

  @override
  State<RecordView> createState() => _RecordViewState();
}

class _RecordViewState extends State<RecordView> {
  final List<double> _heights = [0.05, 0.07, 0.1, 0.07, 0.05];
  final List<String> _lines = [];
  Timer? _timer;
  StreamSubscription<String>? _transcriptionSubscription;
  StreamSubscription<Object>? _errorSubscription;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncAnimation);
    _transcriptionSubscription = widget.controller.transcriptions.listen(
      (text) => setState(() => _lines.add(text)),
    );
    _errorSubscription = widget.controller.errors.listen(_showError);
    _syncAnimation();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncAnimation);
    _transcriptionSubscription?.cancel();
    _errorSubscription?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  void _syncAnimation() {
    if (widget.controller.isRecording) {
      _timer ??= Timer.periodic(const Duration(milliseconds: 150), (_) {
        setState(() => _heights.add(_heights.removeAt(0)));
      });
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$error')));
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _lines.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_lines[index]),
            ),
          ),
        ),
        SizedBox(
          height: screenHeight * 0.1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: _heights.map((height) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 20,
                height: screenHeight * height,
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
        CustomRecordingButton(controller: widget.controller),
        const SizedBox(height: 32),
      ],
    );
  }
}
