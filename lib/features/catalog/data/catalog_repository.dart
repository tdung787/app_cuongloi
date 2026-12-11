import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cache_policy.dart';
import '../../../core/data/user_store.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../../weather/data/weather_repository.dart';
import '../domain/catalog.dart';

final catalogProvider = cachedProvider<Catalog>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/danh-muc', ttl: CachePolicy.catalog, force: force, parse: (j) => Catalog.fromJson(j! as Json)),
);

/// Id thôn người dùng đã chọn (lần mở đầu hoặc tab Thêm); null là chưa chọn.
final myHamletProvider = FutureProvider<int?>((ref) async {
  final v = await ref.watch(userStoreProvider).read(UserKey.hamlet);
  return v is int ? v : null;
});

/// Lưu thôn đã chọn. Thôn là điểm thời tiết mặc định (mục 8), nên thời tiết chuyển sang điểm của thôn.
Future<void> saveHamlet(WidgetRef ref, Hamlet hamlet) async {
  await ref.read(userStoreProvider).write(UserKey.hamlet, hamlet.id);
  ref.invalidate(myHamletProvider);
  final point = hamlet.weatherPointId;
  if (point != null) await ref.read(selectedPointProvider.notifier).select(point);
}
