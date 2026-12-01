import 'package:flutter/material.dart';
import '../../controllers/ai_chat_controller.dart';
import '../../controllers/schedule_controller.dart';
import 'dialogs.dart';

/// 主畫面右下角「牛馬總管」懸浮按鈕（含背景處理進度指示）
class AiAssistantFab extends StatelessWidget {
  final ScheduleController controller;
  final String dateString;

  const AiAssistantFab({
    super.key,
    required this.controller,
    required this.dateString,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AiChatController.instance,
      builder: (context, _) {
        final isAiThinking = AiChatController.instance.isThinking;
        return FloatingActionButton.extended(
          backgroundColor: Colors.orangeAccent,
          foregroundColor: Colors.black,
          onPressed: () => showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (context) => AiAssistantSheet(
              controller: controller,
              selectedDateStr: dateString,
            ),
          ),
          icon: isAiThinking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.black,
                  ),
                )
              : const Icon(Icons.auto_awesome),
          label: Text(
            isAiThinking ? '總管處理中...' : '牛馬總管',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      },
    );
  }
}
