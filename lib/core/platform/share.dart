import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Mở bảng chia sẻ của hệ điều hành. Tách thành provider để test thay bằng bản giả.
typedef ShareText = Future<void> Function(String text, {String? subject});

final shareTextProvider = Provider<ShareText>(
  (ref) =>
      (text, {subject}) => SharePlus.instance.share(ShareParams(text: text, subject: subject)),
);
