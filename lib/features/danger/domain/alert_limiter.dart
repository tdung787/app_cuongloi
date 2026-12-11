import '../../../core/theme/tokens.dart';

/// Mỗi điểm (hoặc bản tin) báo tối đa một lần trong [Pending.dangerRepeat].
///
/// Khi app đang mở, thời gian đo bằng đồng hồ đơn điệu ([elapsed], mặc định Stopwatch) nên đổi giờ máy
/// không làm báo lại sớm hay khoá mãi. Lần báo được lưu theo giờ máy ([toJson]) để còn nhớ khi mở lại app;
/// lúc đọc lại, giờ đã lưu nằm ở tương lai (giờ máy bị lùi) thì coi như vừa báo, nên chỉ chặn thêm tối đa 6 giờ.
/// shortcut: giờ máy bị vặn tới trong lúc app đóng thì lần báo đã lưu hết hạn sớm; muốn chặt hơn thì neo theo giờ máy chủ.
class AlertLimiter {
  AlertLimiter({
    Map<String, Object?> saved = const {},
    DateTime Function() wallNow = DateTime.now,
    Duration Function()? elapsed,
  }) : _wallNow = wallNow,
       _elapsed = elapsed ?? (Stopwatch()..start()).elapsedGetter {
    final now = wallNow(), start = _elapsed();
    saved.forEach((key, value) {
      final at = value is String ? DateTime.tryParse(value) : null;
      if (at == null) return;
      final ago = now.isBefore(at) ? Duration.zero : now.difference(at);
      if (ago < window) _at[key] = start - ago;
    });
  }

  static const window = Pending.dangerRepeat;

  final DateTime Function() _wallNow;
  final Duration Function() _elapsed;

  /// Lần báo theo đồng hồ đơn điệu.
  final _at = <String, Duration>{};

  bool canAlert(String key) {
    final at = _at[key];
    return at == null || _elapsed() - at >= window;
  }

  void mark(String key) => _at[key] = _elapsed();

  /// Các lần báo còn trong hạn, quy ra giờ máy để lưu.
  Map<String, String> toJson() {
    final now = _wallNow(), e = _elapsed();
    return {
      for (final MapEntry(:key, :value) in _at.entries)
        if (e - value < window) key: now.subtract(e - value).toIso8601String(),
    };
  }
}

extension on Stopwatch {
  Duration Function() get elapsedGetter =>
      () => elapsed;
}
