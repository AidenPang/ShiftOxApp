import 'package:flutter/material.dart';
import '../../../controllers/schedule_controller.dart';
import '../../../services/ai_chat_service.dart';

/// 單筆聊天訊息資料模型
class _ChatMessage {
  final String text;
  final bool isUser;
  final bool isError;

  const _ChatMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
  });
}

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
  late final AiChatService _chatService;
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();

  final List<_ChatMessage> _messages = [
    const _ChatMessage(
      text: '早安打工人！🌾 我是牛馬總管。\n你可以直接叫我改班表、記帳，或問我這個月賺了多少、盛飯幾次喔！',
      isUser: false,
    ),
  ];

  bool _isThinking = false;

  static const List<String> _quickPrompts = [
    '我這個月賺多少？',
    '這個月盛飯幾次？',
    '今天晚餐花了 120 元',
    '今天提早到 16:00 下班',
  ];

  @override
  void initState() {
    super.initState();
    _chatService = AiChatService(
      controller: widget.controller,
      selectedDateStr: widget.selectedDateStr,
    );
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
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
    if (text.isEmpty || _isThinking) return;

    if (presetText == null) {
      _inputController.clear();
    }

    setState(() {
      _messages.add(_ChatMessage(text: text, isUser: true));
      _isThinking = true;
    });
    _scrollToBottom();

    try {
      final result = await _chatService.sendMessage(text);
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(text: result.reply, isUser: false));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(
          text: '哎呀，總管連線閃神了：$e',
          isUser: false,
          isError: true,
        ));
      });
    } finally {
      if (mounted) {
        setState(() => _isThinking = false);
        _scrollToBottom();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sheetHeight = MediaQuery.of(context).size.height * 0.72;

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
            _buildHeader(),
            const Divider(height: 1, color: Color(0xFF333333)),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(14),
                itemCount: _messages.length,
                itemBuilder: (context, index) => _buildBubble(_messages[index]),
              ),
            ),
            if (_messages.length == 1 && !_isThinking) _buildQuickChips(),
            if (_isThinking)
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
                    Text('總管正在翻帳本處理中...', style: TextStyle(color: Colors.amberAccent, fontSize: 12)),
                  ],
                ),
              ),
            _buildInputBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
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
            icon: const Icon(Icons.close, color: Colors.grey),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(_ChatMessage msg) {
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
        child: Text(
          msg.text,
          style: TextStyle(
            color: msg.isUser ? Colors.black : Colors.white,
            fontSize: 13.5,
            height: 1.4,
          ),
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

  Widget _buildInputBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
        decoration: const BoxDecoration(
          color: Color(0xFF262626),
          border: Border(top: BorderSide(color: Color(0xFF333333))),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _inputController,
                focusNode: _inputFocusNode,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendText(),
                decoration: InputDecoration(
                  hintText: '對牛馬總管說些什麼...',
                  hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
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
            const SizedBox(width: 6),
            IconButton(
              onPressed: _isThinking ? null : () => _sendText(),
              icon: Icon(
                Icons.send_rounded,
                color: _isThinking ? Colors.grey : Colors.orangeAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
