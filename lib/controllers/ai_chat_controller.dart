import 'package:flutter/material.dart';
import '../services/ai_chat_service.dart';
import 'schedule_controller.dart';

/// 單筆聊天訊息資料模型
class AiChatMessage {
  final String text;
  final bool isUser;
  final bool isError;

  const AiChatMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
  });
}

/// 「牛馬總管」全局對話狀態控制器（關閉彈窗後依然保留對話與背景執行進度）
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

    messages.add(AiChatMessage(text: trimmed, isUser: true));
    isThinking = true;
    notifyListeners();

    try {
      final result = await _chatService!.sendMessage(trimmed);
      messages.add(AiChatMessage(text: result.reply, isUser: false));
    } catch (e) {
      messages.add(AiChatMessage(
        text: '哎呀，總管連線閃神了：$e',
        isUser: false,
        isError: true,
      ));
    } finally {
      isThinking = false;
      notifyListeners();
    }
  }

  /// 清空對話紀錄並重置對話階段
  void clearHistory() {
    if (isThinking) return;
    messages
      ..clear()
      ..add(_welcomeMessage);
    _chatService = null;
    notifyListeners();
  }
}
