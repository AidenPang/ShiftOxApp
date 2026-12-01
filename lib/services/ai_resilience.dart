import 'dart:async';
import 'package:flutter/foundation.dart';

/// Gemini AI 請求抗高併發與 503 / 429 容錯重試工具
class AiResilience {
  static const String primaryModel = 'gemini-4-hydrogen';

  /// 兼顧「準確度」與「速度／每日高配額」的多層備援清單
  static const List<String> fallbackModels = [
    'gemini-3.8-flash',
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite', // 15 RPM / 500 RPD 極速高配額
    'gemini-3.1-flash-lite', // 15 RPM / 500 RPD 極速高配額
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

  /// 執行 AI 請求：遇 503 短暫重試後切換、遇 429 立即切換下一個備援模型
  static Future<T> runWithRetry<T>(
    Future<T> Function(String modelName) action, {
    int maxRetriesPerModel = 1,
  }) async {
    final modelsToTry = [primaryModel, ...fallbackModels];
    Object? lastError;

    for (final modelName in modelsToTry) {
      for (int attempt = 0; attempt <= maxRetriesPerModel; attempt++) {
        try {
          return await action(modelName);
        } catch (e) {
          lastError = e;

          // 若達到每分鐘/每日配額上限 (429)，不浪費時間等待，直接切換下一條線路
          if (isRateLimit429(e)) {
            debugPrint('⚡ [$modelName] 達配額限制 (429)，立即切換備援模型...');
            break;
          }

          if (!isTransient503(e)) {
            rethrow;
          }

          if (attempt < maxRetriesPerModel) {
            debugPrint('⚠️ [$modelName] 遭遇 503 擁擠，600ms 後快速重試...');
            await Future.delayed(const Duration(milliseconds: 600));
          } else {
            debugPrint('🔄 [$modelName] 重試仍 503，切換下一個備援模型...');
          }
        }
      }
    }

    throw Exception(
      '目前所有 AI 備援線路皆忙碌或達免費額度上限，請稍候再試！($lastError)',
    );
  }
}
