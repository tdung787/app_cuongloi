import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cache_policy.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/warning.dart';

/// Mọi bản tin đã phát, mới nhất trước. Bản đã lưu là "bản tin cảnh báo gần nhất" dùng khi mất mạng.
final warningsProvider = cachedProvider<List<Warning>>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/canh-bao', ttl: CachePolicy.news, force: force, parse: (j) => parseData(j, Warning.fromJson)),
);

/// Bản tin đang hiệu lực, cấp cao trước.
final activeWarningsProvider = Provider<List<Warning>>((ref) {
  final all = ref.watch(warningsProvider).value?.data ?? const <Warning>[];
  return all.where((w) => w.status == WarningStatus.active).toList()
    ..sort((a, b) => b.level.number.compareTo(a.level.number));
});

/// Chấm đỏ trên tab Tin: đang có bản tin cấp 2 trở lên.
final newsTabDotProvider = Provider<bool>((ref) => ref.watch(activeWarningsProvider).any((w) => w.level.number >= 2));
