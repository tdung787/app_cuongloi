import '../../../core/data/cache_policy.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/media.dart';

final albumsProvider = cachedProvider<List<Album>>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/thu-vien-anh', ttl: CachePolicy.media, force: force, parse: (j) => parseData(j, Album.fromJson)),
);

final albumProvider = cachedFamily<AlbumDetail, String>(
  (ref, slug, force) => ref
      .watch(cachedLoaderProvider)
      .load(
        '/api/thu-vien-anh/$slug',
        ttl: CachePolicy.media,
        force: force,
        parse: (j) => AlbumDetail.fromJson(j! as Json),
      ),
);

final videosProvider = cachedProvider<List<Video>>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/video', ttl: CachePolicy.media, force: force, parse: (j) => parseData(j, Video.fromJson)),
);
