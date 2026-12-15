import 'package:material_ui/material_ui.dart';

import '../../../core/data/cached_loader.dart';
import '../../../core/network/json_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/state_views.dart';
import '../data/news_repository.dart';
import '../domain/news.dart';
import 'news_card.dart';

/// Các trang sau của một danh sách tin (cuộn xuống thì tải thêm, mỗi lần 12 tin). Giữ trong State của màn,
/// tạo mới khi đổi chuyên mục, đổi chữ tìm hoặc khi trang đầu đổi (kéo để tải lại).
class NewsPager {
  NewsPager(this.loader, {required this.first, this.category, this.query});

  final CachedLoader loader;
  final NewsPage first;
  final String? category;
  final String? query;

  final more = <NewsItem>[];
  late NewsPage _last = first;
  bool loading = false;
  bool failed = false;

  List<NewsItem> get items => [...first.items, ...more];
  bool get hasMore => _last.hasMore;

  /// Tải trang kế. [changed] gọi setState của màn; [isCurrent] false thì bỏ kết quả (màn đã đổi danh sách).
  Future<void> next(VoidCallback changed, {required bool Function() isCurrent}) async {
    if (loading || !hasMore) return;
    loading = true;
    failed = false;
    changed();
    try {
      final page = await fetchNewsPage(loader, category: category, query: query, page: _last.page! + 1);
      if (!isCurrent()) return;
      more.addAll(page.items);
      _last = page;
    } on ApiException {
      failed = true;
    } finally {
      loading = false;
      if (isCurrent()) changed();
    }
  }
}

/// Cuối danh sách: khung xương khi đang tải thêm, nút thử lại khi lỗi.
class NewsPagerFooter extends StatelessWidget {
  const NewsPagerFooter({super.key, required this.pager, required this.onRetry});

  final NewsPager pager;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (pager.failed) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpace.cardGap),
        child: ErrorRetry(message: 'Chưa tải thêm được tin. Kiểm tra kết nối mạng.', onRetry: onRetry),
      );
    }
    if (pager.hasMore) {
      return const Padding(
        padding: EdgeInsets.only(top: AppSpace.cardGap),
        child: NewsCardSkeleton(),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Gần cuối danh sách thì gọi [onEnd] (tải thêm trước khi người dùng chạm đáy).
bool nearEnd(ScrollNotification n) => n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600;
