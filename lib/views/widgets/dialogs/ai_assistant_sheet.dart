import 'package:flutter/material.dart';
import '../../../controllers/ai_chat_controller.dart';
import '../../../controllers/schedule_controller.dart';
import '../../../services/voice_input_service.dart';
import 'ai_action_confirm_card.dart';

/// 彈窗面板：「牛馬總管」AI 智慧助理對話介面
class AiAssistantSheet extends StatefulWidget {
  final ScheduleController controller;
  final String selectedDateStr;

  const AiAssistantSheet({
    super.key,
    required this.controller,
    required this.selectedDateStr,
  });

  @override
  State<AiAssistantSheet> createState() => _AiAssistantSheetState();
}

class _AiAssistantSheetState extends State<AiAssistantSheet> {
  final AiChatController _chatController = AiChatController.instance;
  final VoiceInputService _voiceService = VoiceInputService();
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  bool _isListening = false;

  static const List<String> _quickPrompts = [
    '我這個月賺多少？',
    '這個月盛飯幾次？',
    '今天晚餐花了 120 元',
    '今天提早到 16:00 下班',
  ];

  @override
  void initState() {
    super.initState();
    _chatController.addListener(_onChatUpdated);
    _scrollToBottom();
  }

  @override
  void dispose() {
    _voiceService.cancel();
    _chatController.removeListener(_onChatUpdated);
    _inputController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceInput() async {
    if (_chatController.isThinking) return;
    if (_isListening) {
      await _voiceService.stopListening();
      return;
    }

    await _voiceService.startListening(
      onPartialResult: (recognized) {
        if (!mounted) return;
        _inputController.text = recognized;
        _inputController.selection = TextSelection.fromPosition(
          TextPosition(offset: recognized.length),
        );
      },
      onFinalResult: (finalText) {
        if (!mounted) return;
        _inputController.clear();
        _sendText(finalText);
      },
      onError: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('🎤 語音辨識：$msg')),
        );
      },
      onListeningChanged: (listening) {
        if (mounted) setState(() => _isListening = listening);
      },
    );
  }

  void _onChatUpdated() {
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendText([String? presetText]) async {
    final text = (presetText ?? _inputController.text).trim();
    if (text.isEmpty || _chatController.isThinking) return;

    if (presetText == null) {
      _inputController.clear();
    }

    await _chatController.sendMessage(
      text: text,
      scheduleController: widget.controller,
      selectedDateStr: widget.selectedDateStr,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sheetHeight = MediaQuery.of(context).size.height * 0.72;

    return ListenableBuilder(
      listenable: _chatController,
      builder: (context, _) {
        final messages = _chatController.messages;
        final isThinking = _chatController.isThinking;

        return Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Container(
            height: sheetHeight,
            decoration: const BoxDecoration(
              color: Color(0xFF1E1E1E),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                _buildHeader(isThinking),
                const Divider(height: 1, color: Color(0xFF333333)),
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(14),
                    itemCount: messages.length,
                    itemBuilder: (context, index) => _buildBubble(index, messages[index]),
                  ),
                ),
                if (messages.length == 1 && !isThinking) _buildQuickChips(),
                if (isThinking)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.orangeAccent),
                        ),
                        SizedBox(width: 8),
                        Text('總管正在翻帳本處理中（關閉視窗仍會在背景完成）...', style: TextStyle(color: Colors.amberAccent, fontSize: 11.5)),
                      ],
                    ),
                  ),
                _buildInputBar(isThinking),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(bool isThinking) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 16,
            backgroundColor: Colors.orangeAccent,
            child: Text('🌾', style: TextStyle(fontSize: 16)),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('牛馬總管 AI 助理', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                Text('自然語言排班・記帳・查薪資', style: TextStyle(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
          IconButton(
            tooltip: '清空對話紀錄',
            icon: const Icon(Icons.delete_outline, color: Colors.grey, size: 20),
            onPressed: isThinking ? null : _chatController.clearHistory,
          ),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.grey),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(int index, AiChatMessage msg) {
    return Align(
      alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: msg.isUser
              ? const Color(0xFFD0BCFF)
              : (msg.isError ? const Color(0xFF4A2020) : const Color(0xFF2C2C2C)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              msg.text,
              style: TextStyle(
                color: msg.isUser ? Colors.black : Colors.white,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            if (msg.pendingActions.isNotEmpty)
              AiActionConfirmCard(
                actions: msg.pendingActions,
                status: msg.actionStatus,
                onConfirm: () => _chatController.confirmMessageActions(
                  index,
                  widget.controller,
                  reloadDateStr: widget.selectedDateStr,
                ),
                onCancel: () => _chatController.cancelMessageActions(index),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickChips() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _quickPrompts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final prompt = _quickPrompts[index];
          return ActionChip(
            backgroundColor: const Color(0xFF2C2C2C),
            side: BorderSide(color: Colors.orangeAccent.withAlpha(100)),
            label: Text(prompt, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
            onPressed: () => _sendText(prompt),
          );
        },
      ),
    );
  }

  Widget _buildInputBar(bool isThinking) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
        decoration: const BoxDecoration(
          color: Color(0xFF262626),
          border: Border(top: BorderSide(color: Color(0xFF333333))),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: _isListening ? '停止並送出' : '語音輸入',
              onPressed: isThinking ? null : _toggleVoiceInput,
              icon: CircleAvatar(
                radius: 18,
                backgroundColor: _isListening ? Colors.redAccent : const Color(0xFF333333),
                child: Icon(
                  _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                  color: _isListening ? Colors.white : Colors.orangeAccent,
                  size: 20,
                ),
              ),
            ),
            Expanded(
              child: TextField(
                controller: _inputController,
                focusNode: _inputFocusNode,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendText(),
                decoration: InputDecoration(
                  hintText: _isListening ? '🎤 正在聆聽中，請說話...' : '對牛馬總管說些什麼...',
                  hintStyle: TextStyle(
                    color: _isListening ? Colors.orangeAccent : Colors.grey,
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: const Color(0xFF1A1A1A),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              onPressed: isThinking ? null : () => _sendText(),
              icon: Icon(
                Icons.send_rounded,
                color: isThinking ? Colors.grey : Colors.orangeAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
