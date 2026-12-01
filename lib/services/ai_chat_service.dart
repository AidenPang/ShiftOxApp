import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../controllers/schedule_controller.dart';
import '../models/pending_ai_action.dart';
import 'ai_resilience.dart';
import 'ai_tools.dart';
import 'api_keys.dart';

/// 單次對話回應結果
class AiChatResult {
  final String reply;
  final List<PendingAiAction> pendingActions;

  const AiChatResult({
    required this.reply,
    this.pendingActions = const [],
  });
}

/// 「牛馬總管」AI 對話服務（原生 REST API 實作，完整保留 Gemini 4/3.x thoughtSignature）
class AiChatService {
  final ScheduleController controller;
  String selectedDateStr;
  final List<Map<String, dynamic>> _history = [];
  final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);

  AiChatService({
    required this.controller,
    required this.selectedDateStr,
  });

  void dispose() {
    _httpClient.close(force: true);
  }

  String _buildSystemPrompt() {
    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    return '''
你是「牛馬日誌 (ShiftOx)」App 裡的專屬 AI 助理，名叫「牛馬總管」。
你的個性幽默、溫暖、懂打工人的辛酸，說話簡潔俐落、重點明確（使用繁體中文，偶爾可用 🌾、💸、💪 等 Emoji）。

【重要時間資訊】
- 真實的今天日期：$todayStr
- 使用者目前在日曆上選取的日期：$selectedDateStr
- 當使用者說「今天」時，請使用 $todayStr（除非語境明顯指選取日期）；說「這天/這一天」時使用 $selectedDateStr；說「這個月」時使用 ${todayStr.substring(0, 7)}。

【核心能力與準則】
1. 當使用者要新增/修改班表（例如「今天提早到4點下班」）、記帳（「晚餐花120元」）、或查詢統計（「這個月賺多少？」、「這個月盛飯幾次？」）時，**務必優先呼叫對應的本地工具函式**，不要自己瞎編數字！
2. **更正／修改／刪除既有紀錄（極重要！）**：如果使用者說「不對，剛剛那筆錯了」、「金額應該是XX」、「其實是這天／這個項目」、「幫我改掉／刪掉剛剛那個」，**嚴禁再呼叫 `add_transaction` 新增一筆重複紀錄！** 請先呼叫 `query_day_detail` 查出該日明細與 `index`，再呼叫 `edit_transaction`、`delete_transaction`、`upsert_work_shift(replace_existing: true, index: ...)` 或 `delete_work_shift` 直接覆蓋或刪除原本的錯誤紀錄（若改錯日期，請先刪除舊日期的那筆，再新增到正確日期）。
3. 注意理財鐵則：查詢結算時請明確區分「當月預估薪資（未發薪）」與「手頭現有現金 / 今日伙食安全額度」。
4. 複合指令務必同時執行（極重要！）：若使用者一句話同時包含多件事（例如「昨天有代班，然後晚餐花了150元」），**務必在同一輪同時呼叫所有對應工具**（同時呼叫 `upsert_work_shift` 與 `add_transaction`），絕不可遺漏其中一項！若「代班／晚班」未說明時間，預設為 `17:00` 上班、`22:00` 下班。
5. 執行寫入或修改工具成功後，請用簡短清楚的語氣向主人回報結果。
''';
  }

  /// 直接呼叫 Gemini v1beta REST API，完整保留 thoughtSignature 與所有原始欄位
  Future<Map<String, dynamic>> _callGenerateContent(String modelName) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$modelName:generateContent?key=$geminiApiKey',
    );

    final Map<String, dynamic> payload = {
      'systemInstruction': {
        'parts': [
          {'text': _buildSystemPrompt()}
        ],
      },
      'contents': _history,
      'tools': AiTools.declarations.map((t) => t.toJson()).toList(),
    };

    // Gemini 4 / 3.x 標準版預設高思考耗時較長，調低思考等級以大幅提升對話速度
    if ((modelName.startsWith('gemini-4') || modelName.startsWith('gemini-3')) &&
        !modelName.contains('lite')) {
      payload['generationConfig'] = {
        'thinkingConfig': {'thinkingLevel': 'low'},
      };
    }

    final body = await () async {
      final request = await _httpClient.postUrl(uri);
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(payload));

      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        String errorMsg = text;
        try {
          final errJson = jsonDecode(text);
          if (errJson is Map && errJson['error'] is Map) {
            errorMsg = errJson['error']['message']?.toString() ?? text;
          }
        } catch (_) {}
        throw HttpException('HTTP ${response.statusCode}: $errorMsg', uri: uri);
      }
      return text;
    }()
        .timeout(const Duration(seconds: 18));

    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      throw Exception('Gemini 未回傳任何候選結果');
    }

    final content = candidates.first['content'];
    if (content is! Map) {
      throw Exception('Gemini 回應格式異常');
    }
    return Map<String, dynamic>.from(content);
  }

  /// 發送訊息並自動處理多輪 Function Calling（寫入操作會暫存待使用者確認）
  Future<AiChatResult> sendMessage(String userMessage) async {
    final int rollbackIndex = _history.length;
    final List<PendingAiAction> pendingActions = [];

    try {
      _history.add({
        'role': 'user',
        'parts': [
          {'text': userMessage}
        ],
      });

      Map<String, dynamic> modelContent = await AiResilience.runWithRetry(
        _callGenerateContent,
      );
      _history.add(modelContent);

      int rounds = 0;
      while (rounds < 5) {
        final parts = (modelContent['parts'] as List?) ?? [];
        final functionCalls = <Map<String, dynamic>>[];

        for (final part in parts) {
          if (part is Map && part['functionCall'] is Map) {
            functionCalls.add(Map<String, dynamic>.from(part['functionCall']));
          }
        }

        if (functionCalls.isEmpty) break;
        rounds++;

        final responseParts = <Map<String, dynamic>>[];
        bool hasReadQuery = false;
        for (final call in functionCalls) {
          final name = call['name']?.toString() ?? '';
          final rawArgs = call['args'];
          final args = rawArgs is Map
              ? Map<String, Object?>.from(rawArgs)
              : <String, Object?>{};

          final Map<String, Object?> result;
          if (AiTools.isWriteTool(name)) {
            pendingActions.add(PendingAiAction.fromToolCall(name, args));
            result = {
              'status': 'pending_user_confirmation',
              'message': '已整理好操作預覽，等待使用者點擊「確認寫入」按鈕後才會實際寫入資料庫。',
            };
          } else {
            hasReadQuery = true;
            result = await AiTools.execute(name, args, controller);
          }

          responseParts.add({
            'functionResponse': {
              'name': name,
              'response': result,
            },
          });
        }

        _history.add({
          'role': 'user',
          'parts': responseParts,
        });

        // 若本輪只有寫入操作、沒有查詢需求，直接產生確認卡片，省去第二趟 API 來回延遲與額度！
        if (!hasReadQuery && pendingActions.isNotEmpty) {
          final quickReply = '已為您整理好以下 ${pendingActions.length} 項操作，請確認無誤後點擊「確認寫入」：';
          _history.add({
            'role': 'model',
            'parts': [
              {'text': quickReply}
            ],
          });
          return AiChatResult(
            reply: quickReply,
            pendingActions: pendingActions,
          );
        }

        modelContent = await AiResilience.runWithRetry(
          _callGenerateContent,
        );
        _history.add(modelContent);
      }

      final finalParts = (modelContent['parts'] as List?) ?? [];
      final buffer = StringBuffer();
      for (final part in finalParts) {
        if (part is Map && part['thought'] != true && part['text'] is String) {
          buffer.write(part['text']);
        }
      }

      final text = buffer.toString().trim();
      return AiChatResult(
        reply: text.isEmpty ? '請確認以下操作內容：' : text,
        pendingActions: pendingActions,
      );
    } catch (_) {
      if (_history.length > rollbackIndex) {
        _history.removeRange(rollbackIndex, _history.length);
      }
      rethrow;
    }
  }
}
