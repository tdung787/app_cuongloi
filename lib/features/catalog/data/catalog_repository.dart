import '../../../core/data/cache_policy.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/catalog.dart';

final catalogProvider = cachedProvider<Catalog>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/danh-muc', ttl: CachePolicy.catalog, force: force, parse: (j) => Catalog.fromJson(j! as Json)),
);
