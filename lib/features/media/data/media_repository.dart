import '../../../core/data/cache_policy.dart';
import '../../../core/data/cached_loader.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/media.dart';

/// Trang đầu thư viện ảnh (12 album mỗi trang), có lưu để xem khi mất mạng.
final albumsProvider = cachedProvider<Paged<Album>>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load(
        '/api/thu-vien-anh',
        ttl: CachePolicy.media,
        force: force,
        parse: (j) => Paged.fromJson(j! as Json, Album.fromJson),
      ),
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

/// Trang đầu danh sách video, có lưu.
final videosProvider = cachedProvider<Paged<Video>>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load(
        '/api/video',
        ttl: CachePolicy.media,
        force: force,
        parse: (j) => Paged.fromJson(j! as Json, Video.fromJson),
      ),
);

/// Trang sau (cuộn tải thêm): không lưu.
Future<Paged<T>> fetchMediaPage<T>(CachedLoader loader, String path, int page, T Function(Json json) item) => loader
    .load(path, query: {'trang': '$page'}, parse: (j) => Paged.fromJson(j! as Json, item), store: false)
    .last
    .then((c) => c.data);
