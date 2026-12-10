import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// "Nghe bài" bằng giọng đọc tiếng Việt của máy (không gửi chữ đi đâu).
class Speaker {
  Speaker();

  static const _language = 'vi-VN';
  FlutterTts? _tts;
  bool _stopped = false;

  /// Đọc lần lượt từng đoạn (máy Android giới hạn độ dài mỗi lần đọc). Trả false khi máy không có giọng tiếng Việt.
  /// Xong hoặc bị [stop] thì Future hoàn tất.
  Future<bool> speak(List<String> parts) async {
    final tts = _tts ??= FlutterTts();
    if (await tts.isLanguageAvailable(_language) != true) return false;
    await tts.setLanguage(_language);
    await tts.awaitSpeakCompletion(true);
    _stopped = false;
    for (final p in parts) {
      if (_stopped) break;
      await tts.speak(p);
    }
    return true;
  }

  Future<void> stop() async {
    _stopped = true;
    await _tts?.stop();
  }
}

final speakerProvider = Provider<Speaker>((ref) {
  final speaker = Speaker();
  ref.onDispose(speaker.stop);
  return speaker;
});
