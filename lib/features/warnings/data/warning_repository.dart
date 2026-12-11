import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cache_policy.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/warning.dart';

/// `GET /api/canh-bao`: bản tin đang hiệu lực (cấp cao trước), rồi lịch sử 30 ngày (mới trước), tối đa 30 bản.
/// App giữ nguyên thứ tự của máy chủ.
class WarningFeed {
  WarningFeed.fromJson(Json j) : items = parseItems(j, Warning.fromJson), serverNow = parseTimeOrNull(j['bay_gio']);

  final List<Warning> items;

  /// Giờ máy chủ lúc trả lời (`bay_gio`): giờ "dữ liệu lúc" khi mất mạng.
  final DateTime? serverNow;
}

/// Mọi bản tin đã phát. Bản đã lưu là "bản tin cảnh báo gần nhất" dùng khi mất mạng.
final warningsProvider = cachedProvider<WarningFeed>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/canh-bao', ttl: CachePolicy.news, force: force, parse: (j) => WarningFeed.fromJson(j! as Json)),
);

/// Bản tin đang hiệu lực, theo thứ tự máy chủ (cấp cao trước). Không gồm bản chưa tới giờ hiệu lực.
final activeWarningsProvider = Provider<List<Warning>>((ref) {
  final all = ref.watch(warningsProvider).value?.data.items ?? const <Warning>[];
  return all.where((w) => w.status == WarningStatus.active).toList();
});

/// Chấm đỏ trên tab Tin: đang có bản tin cấp 2 trở lên.
final newsTabDotProvider = Provider<bool>((ref) => ref.watch(activeWarningsProvider).any((w) => w.level.number >= 2));
