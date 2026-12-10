import '../../../core/data/cache_policy.dart';
import '../../../core/data/cached_loader.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/news.dart';

NewsPage _page(Object? j) => NewsPage.fromJson(j! as Json);

/// Trang đầu theo chuyên mục (null là Tất cả), có lưu để xem khi mất mạng.
final newsFirstPageProvider = cachedFamily<NewsPage, String?>(
  (ref, category, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/tin-tuc', query: {'chuyen-muc': ?category}, ttl: CachePolicy.news, force: force, parse: _page),
);

/// Chi tiết tin. Bài đã mở được lưu lại, nên cẩm nang đã đọc vẫn mở được khi mất mạng.
final newsArticleProvider = cachedFamily<NewsArticle, String>(
  (ref, slug, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/tin-tuc/$slug', ttl: CachePolicy.news, force: force, parse: (j) => NewsArticle.fromJson(j! as Json)),
);

/// Trang sau (cuộn tải thêm) và kết quả tìm: không lưu.
Future<NewsPage> fetchNewsPage(CachedLoader loader, {String? category, String? query, int page = 1}) => loader
    .load(
      '/api/tin-tuc',
      query: {'chuyen-muc': ?category, if (query != null && query.isNotEmpty) 'q': query, 'trang': '$page'},
      parse: _page,
      store: false,
    )
    .last
    .then((c) => c.data);
