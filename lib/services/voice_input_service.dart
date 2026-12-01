import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// 語音辨識輸入服務（調用系統語音引擎，支援繁體中文即時辨識）
class VoiceInputService {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;

  bool get isListening => _speech.isListening;

  /// 開始語音聆聽（點一下開始，說完停頓 3 秒或手動停止即自動送出）
  Future<bool> startListening({
    required void Function(String recognizedText) onPartialResult,
    required void Function(String finalText) onFinalResult,
    required void Function(String errorMessage) onError,
    required void Function(bool listening) onListeningChanged,
  }) async {
    try {
      if (!_initialized) {
        _initialized = await _speech.initialize(
          onStatus: (status) {
            final listening = status == SpeechToText.listeningStatus;
            onListeningChanged(listening);
          },
          onError: (error) {
            onListeningChanged(false);
            onError(error.errorMsg);
          },
        );
      }

      if (!_initialized) {
        onError('無法啟用麥克風或語音辨識服務，請確認已授予麥克風權限。');
        return false;
      }

      onListeningChanged(true);
      await _speech.listen(
        onResult: (result) {
          final text = result.recognizedWords.trim();
          if (result.finalResult) {
            onListeningChanged(false);
            if (text.isNotEmpty) {
              onFinalResult(text);
            }
          } else {
            onPartialResult(text);
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: 'zh_TW',
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
        ),
      );
      return true;
    } catch (e) {
      debugPrint('語音辨識啟動失敗: $e');
      onListeningChanged(false);
      onError('語音啟動失敗：$e');
      return false;
    }
  }

  /// 手動停止聆聽並觸發最終結果
  Future<void> stopListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
  }

  /// 關閉釋放語音資源
  Future<void> cancel() async {
    if (_speech.isListening) {
      await _speech.cancel();
    }
  }
}
