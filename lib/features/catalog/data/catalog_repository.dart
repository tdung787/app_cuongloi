import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cache_policy.dart';
import '../../../core/data/user_store.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/catalog.dart';

final catalogProvider = cachedProvider<Catalog>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/danh-muc', ttl: CachePolicy.catalog, force: force, parse: (j) => Catalog.fromJson(j! as Json)),
);

/// Id thôn người dùng đã chọn (lần mở đầu, giai đoạn 6); null là chưa chọn.
final myHamletProvider = FutureProvider<int?>((ref) async {
  final v = await ref.watch(userStoreProvider).read(UserKey.hamlet);
  return v is int ? v : null;
});
