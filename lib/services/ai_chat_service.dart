import 'package:google_generative_ai/google_generative_ai.dart';
import '../controllers/schedule_controller.dart';
import 'ai_resilience.dart';
import 'ai_tools.dart';
import 'api_keys.dart';

/// 單次對話回應結果
class AiChatResult {
  final String reply;
  final bool didMutateData;

  const AiChatResult({
    required this.reply,
    this.didMutateData = false,
  });
}

/// 「牛馬總管」AI 對話服務（整合 Gemini 3.6 Flash、Function Calling 與 503 自動重試備援）
class AiChatService {
  final ScheduleController controller;
  final String selectedDateStr;
  late String _activeModelName;
  late ChatSession _chat;

  AiChatService({
    required this.controller,
    required this.selectedDateStr,
  }) {
    _activeModelName = AiResilience.primaryModel;
    _chat = _buildModel(_activeModelName).startChat();
  }

  GenerativeModel _buildModel(String modelName) {
    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    return GenerativeModel(
      model: modelName,
      apiKey: geminiApiKey,
      tools: AiTools.declarations,
      systemInstruction: Content.system('''
你是「牛馬日誌 (ShiftOx)」App 裡的專屬 AI 助理，名叫「牛馬總管」。
你的個性幽默、溫暖、懂打工人的辛酸，說話簡潔俐落、重點明確（使用繁體中文，偶爾可用 🌾、💸、💪 等 Emoji）。

【重要時間資訊】
- 真實的今天日期：$todayStr
- 使用者目前在日曆上選取的日期：$selectedDateStr
- 當使用者說「今天」時，請使用 $todayStr（除非語境明顯指選取日期）；說「這天/這一天」時使用 $selectedDateStr；說「這個月」時使用 ${todayStr.substring(0, 7)}。

【核心能力與準則】
1. 當使用者要新增/修改班表（例如「今天提早到4點下班」）、記帳（「晚餐花120元」）、或查詢統計（「這個月賺多少？」、「這個月盛飯幾次？」）時，**務必優先呼叫對應的本地工具函式**，不要自己瞎編數字！
2. 注意理財鐵則：查詢結算時請明確區分「當月預估薪資（未發薪）」與「手頭現有現金 / 今日伙食安全額度」。
3. 執行寫入工具成功後，請用簡短清楚的語氣向主人回報已更新的內容與影響的數據。
'''),
    );
  }

  /// 帶 503 重試與備援模型無縫切換的訊息發送
  Future<GenerateContentResponse> _sendWithResilience(Content content) {
    return AiResilience.runWithRetry((modelName) async {
      if (modelName != _activeModelName) {
        final savedHistory = _chat.history.toList();
        _activeModelName = modelName;
        _chat = _buildModel(modelName).startChat(history: savedHistory);
      }
      return _chat.sendMessage(content);
    });
  }

  /// 發送訊息並自動處理多輪 Function Calling
  Future<AiChatResult> sendMessage(String userMessage) async {
    bool didMutate = false;
    var response = await _sendWithResilience(Content.text(userMessage));

    int rounds = 0;
    while (response.functionCalls.isNotEmpty && rounds < 5) {
      rounds++;
      final calls = response.functionCalls.toList();
      final List<FunctionResponse> functionResponses = [];

      for (final call in calls) {
        if (call.name == 'upsert_work_shift' || call.name == 'add_transaction') {
          didMutate = true;
        }
        final result = await AiTools.execute(call.name, call.args, controller);
        functionResponses.add(FunctionResponse(call.name, result));
      }

      response = await _sendWithResilience(
        Content.functionResponses(functionResponses),
      );
    }

    final text = response.text?.trim();
    return AiChatResult(
      reply: (text == null || text.isEmpty) ? '總管已處理完畢！' : text,
      didMutateData: didMutate,
    );
  }
}
