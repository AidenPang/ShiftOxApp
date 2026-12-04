import 'package:flutter/material.dart';
import '../models/pending_ai_action.dart';
import '../services/ai_chat_service.dart';
import '../services/ai_tools.dart';
import 'schedule_controller.dart';

/// 待確認操作狀態
enum AiActionStatus { none, pending, confirmed, cancelled }

/// 單筆聊天訊息資料模型
class AiChatMessage {
  final String text;
  final bool isUser;
  final bool isError;
  final List<PendingAiAction> pendingActions;
  final AiActionStatus actionStatus;

  const AiChatMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
    this.pendingActions = const [],
    this.actionStatus = AiActionStatus.none,
  });

  AiChatMessage copyWith({AiActionStatus? actionStatus}) {
    return AiChatMessage(
      text: text,
      isUser: isUser,
      isError: isError,
      pendingActions: pendingActions,
      actionStatus: actionStatus ?? this.actionStatus,
    );
  }
}

/// 「牛馬總管」全局對話狀態控制器（關閉彈窗後依然保留對話、背景執行與操作確認狀態）
class AiChatController extends ChangeNotifier {
  static final AiChatController instance = AiChatController._();
  AiChatController._();

  static const AiChatMessage _welcomeMessage = AiChatMessage(
    text: '早安打工人！🌾 我是牛馬總管。\n你可以直接叫我改班表、記帳，或問我這個月賺了多少、盛飯幾次喔！',
    isUser: false,
  );

  final List<AiChatMessage> messages = [_welcomeMessage];
  bool isThinking = false;
  AiChatService? _chatService;

  /// 發送訊息（即使關閉對話視窗，請求仍會在背景完成並保留結果）
  Future<void> sendMessage({
    required String text,
    required ScheduleController scheduleController,
    required String selectedDateStr,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || isThinking) return;

    _chatService ??= AiChatService(
      controller: scheduleController,
      selectedDateStr: selectedDateStr,
    );
    _chatService!.selectedDateStr = selectedDateStr;

    messages.add(AiChatMessage(text: trimmed, isUser: true));
    isThinking = true;
    notifyListeners();

    try {
      final result = await _chatService!.sendMessage(trimmed);
      messages.add(
        AiChatMessage(
          text: result.reply,
          isUser: false,
          pendingActions: result.pendingActions,
          actionStatus: result.pendingActions.isNotEmpty
              ? AiActionStatus.pending
              : AiActionStatus.none,
        ),
      );
    } catch (e) {
      messages.add(
        AiChatMessage(
          text: '哎呀，總管連線閃神了：$e',
          isUser: false,
          isError: true,
        ),
      );
    } finally {
      isThinking = false;
      notifyListeners();
    }
  }

  /// 確認執行該訊息夾帶的待寫入操作
  Future<void> confirmMessageActions(
    int messageIndex,
    ScheduleController scheduleController, {
    String? reloadDateStr,
  }) async {
    if (messageIndex < 0 || messageIndex >= messages.length) return;
    final msg = messages[messageIndex];
    if (msg.actionStatus != AiActionStatus.pending) return;

    for (final action in msg.pendingActions) {
      await AiTools.execute(action.toolName, action.args, scheduleController);
    }

    if (reloadDateStr != null && reloadDateStr.length == 10) {
      await scheduleController.loadScheduleByDate(reloadDateStr);
    }

    messages[messageIndex] = msg.copyWith(actionStatus: AiActionStatus.confirmed);
    notifyListeners();
  }

  /// 取消該訊息夾帶的待寫入操作
  void cancelMessageActions(int messageIndex) {
    if (messageIndex < 0 || messageIndex >= messages.length) return;
    final msg = messages[messageIndex];
    if (msg.actionStatus != AiActionStatus.pending) return;

    messages[messageIndex] = msg.copyWith(actionStatus: AiActionStatus.cancelled);
    notifyListeners();
  }

  /// 清空對話紀錄並重置對話階段
  void clearHistory() {
    if (isThinking) return;
    messages
      ..clear()
      ..add(_welcomeMessage);
    _chatService?.dispose();
    _chatService = null;
    notifyListeners();
  }
}
