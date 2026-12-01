import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';

/// Gemini AI 請求抗高併發與 503 / 429 / 網路抖動容錯重試工具
class AiResilience {
  static const String primaryModel = 'gemini-3.5-flash-lite';

  /// 極速高配額為主、高精度接力的多層備援清單
  static const List<String> fallbackModels = [
    'gemini-3.1-flash-lite', // 15 RPM / 500 RPD 極速高配額
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
    'gemini-3.6-flash',
    'gemini-2.5-flash',
  ];

  /// 判斷是否為暫時性伺服器擁擠錯誤 (HTTP 503 / Overloaded / Unavailable)
  static bool isTransient503(Object error) {
    final msg = error.toString().toLowerCase();
    return msg.contains('503') ||
        msg.contains('overloaded') ||
        msg.contains('unavailable') ||
        msg.contains('service unavailable') ||
        msg.contains('try again');
  }

  /// 判斷是否為請求配額或頻率限制 (HTTP 429 / Quota / Resource Exhausted)
  static bool isRateLimit429(Object error) {
    final msg = error.toString().toLowerCase();
    return msg.contains('429') ||
        msg.contains('quota') ||
        msg.contains('rate limit') ||
        msg.contains('resource exhausted');
  }

  /// 判斷是否為手機網路瞬間中斷或超時 (SocketException / errno = 103 / Timeout)
  static bool isTransientNetwork(Object error) {
    if (error is SocketException || error is TimeoutException) return true;
    final msg = error.toString().toLowerCase();
    return msg.contains('socketexception') ||
        msg.contains('clientexception') ||
        msg.contains('connection abort') ||
        msg.contains('connection reset') ||
        msg.contains('errno = 103') ||
        msg.contains('timed out');
  }

  /// 執行 AI 請求：遇 503 / 網路抖動短暫重試後切換、遇 429 或超時立即切換下一個備援模型，總耗時上限 45 秒
  static Future<T> runWithRetry<T>(
    Future<T> Function(String modelName) action, {
    int maxRetriesPerModel = 1,
  }) async {
    final modelsToTry = [primaryModel, ...fallbackModels];
    final stopwatch = Stopwatch()..start();
    Object? lastError;

    for (final modelName in modelsToTry) {
      if (stopwatch.elapsed.inSeconds >= 45) {
        debugPrint('⏱️ 已達總等待上限 45 秒，停止切換備援');
        break;
      }

      for (int attempt = 0; attempt <= maxRetriesPerModel; attempt++) {
        try {
          debugPrint('🤖 嘗試呼叫 [$modelName] (第 ${attempt + 1} 次)...');
          final result = await action(modelName);
          debugPrint('✅ [$modelName] 成功回應 (${stopwatch.elapsedMilliseconds}ms)');
          return result;
        } catch (e) {
          lastError = e;

          // 達配額上限 (429) 或請求超時 (TimeoutException)，直接切換下一個更快的模型
          if (isRateLimit429(e) || e is TimeoutException) {
            debugPrint('⚡ [$modelName] 達配額或超時 ($e)，立即切換備援模型...');
            break;
          }

          if (!isTransient503(e) && !isTransientNetwork(e)) {
            rethrow;
          }

          if (attempt < maxRetriesPerModel) {
            debugPrint('⚠️ [$modelName] 遭遇暫時異常 ($e)，500ms 後快速重試...');
            await Future.delayed(const Duration(milliseconds: 500));
          } else {
            debugPrint('🔄 [$modelName] 重試仍失敗，切換下一個備援模型...');
          }
        }
      }
    }

    throw Exception(
      '目前 AI 連線忙碌或網路無回應，請確認網路連線後再試！($lastError)',
    );
  }
}
