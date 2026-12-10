import '../../../core/data/cache_policy.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/home_data.dart';

final homeProvider = cachedProvider<HomeData>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/trang-chu', ttl: CachePolicy.news, force: force, parse: (j) => HomeData.fromJson(j! as Json)),
);
