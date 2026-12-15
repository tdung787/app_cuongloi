import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Chuyên mục của bài cẩm nang ứng phó (mục 13).
const guideCategory = 'huong-dan';

/// Bài cẩm nang đã mở, còn trong bộ nhớ đệm nên đọc được khi mất mạng; mới đăng trước.
/// Đọc thẳng từ bộ nhớ đệm, không cần mạng.
final savedGuidesProvider = FutureProvider.autoDispose<List<NewsItem>>((ref) async {
  final loader = ref.watch(cachedLoaderProvider);
  final cache = loader.cache;
  final out = <NewsItem>[];
  for (final key in await cache.keys()) {
    if (!key.startsWith('/api/tin-tuc/')) continue;
    try {
      final item = NewsItem.fromJson(loader.screen(key, (await cache.read(key))!.body)! as Json);
      if (item.category?.key == guideCategory) out.add(item);
    } catch (_) {
      // mục hỏng hay đã bị xoá giữa chừng: bỏ qua
    }
  }
  final epoch = DateTime(0); // không rõ giờ đăng: xuống cuối
  return out..sort((a, b) => (b.publishedAt ?? epoch).compareTo(a.publishedAt ?? epoch));
});
