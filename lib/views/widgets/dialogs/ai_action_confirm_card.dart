import 'package:flutter/material.dart';
import '../../../controllers/ai_chat_controller.dart';
import '../../../models/pending_ai_action.dart';

/// AI 對話氣泡內的「待確認寫入操作卡片」
class AiActionConfirmCard extends StatelessWidget {
  final List<PendingAiAction> actions;
  final AiActionStatus status;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const AiActionConfirmCard({
    super.key,
    required this.actions,
    required this.status,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: status == AiActionStatus.pending
              ? Colors.orangeAccent.withAlpha(140)
              : Colors.white12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final action in actions) ...[
            Text(
              action.title,
              style: TextStyle(
                color: action.isDelete ? Colors.redAccent : Colors.orangeAccent,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              action.detail,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            if (action != actions.last) const Divider(height: 12, color: Colors.white12),
          ],
          const SizedBox(height: 10),
          if (status == AiActionStatus.pending)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey,
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                    onPressed: onCancel,
                    child: const Text('取消', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orangeAccent,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                    onPressed: onConfirm,
                    child: const Text(
                      '確認寫入',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Icon(
                  status == AiActionStatus.confirmed
                      ? Icons.check_circle
                      : Icons.cancel,
                  size: 15,
                  color: status == AiActionStatus.confirmed
                      ? Colors.greenAccent
                      : Colors.grey,
                ),
                const SizedBox(width: 6),
                Text(
                  status == AiActionStatus.confirmed ? '已確認並寫入日誌' : '已取消此操作',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: status == AiActionStatus.confirmed
                        ? Colors.greenAccent
                        : Colors.grey,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
