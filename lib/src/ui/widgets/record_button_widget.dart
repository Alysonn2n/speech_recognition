import 'package:material_ui/material_ui.dart';

import '../../task/record_task_controller.dart';

class CustomRecordingButton extends StatelessWidget {
  const CustomRecordingButton({super.key, required this.controller});

  final RecordTaskController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isRecording = controller.isRecording;
        final isBusy = controller.isBusy;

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
              color: isBusy ? Colors.blueGrey : Colors.blue,
              shape: BoxShape.circle,
            ),
            child: MaterialButton(
              onPressed: isBusy ? null : controller.toggle,
              shape: const CircleBorder(),
              child: Icon(
                isRecording ? Icons.stop : Icons.mic,
                color: Colors.white,
              ),
            ),
          ),
        );
      },
    );
  }
}
