import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/state_views.dart';
import '../data/news_repository.dart';
import '../domain/news.dart';
import 'news_card.dart';
import 'news_list_page.dart';
import 'news_pager.dart';

/// Cẩm nang ứng phó (mục 13): bài chuyên mục `huong-dan`. Bài đã mở được lưu để đọc khi mất mạng,
/// gom vào nhóm "Đọc được khi mất mạng" ở đầu.
class GuidePage extends ConsumerStatefulWidget {
  const GuidePage({super.key});

  @override
  ConsumerState<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends ConsumerState<GuidePage> {
  NewsPager? _pager;

  NewsPager _pagerFor(NewsPage first) {
    final p = _pager;
    if (p != null && identical(p.first, first)) return p;
    return _pager = NewsPager(ref.read(cachedLoaderProvider), first: first, category: guideCategory);
  }

  void _loadMore(NewsPager pager) => pager.next(() => setState(() {}), isCurrent: () => mounted && _pager == pager);

  Future<void> _refresh() async {
    setState(() => _pager = null);
    ref.invalidate(savedGuidesProvider);
    await ref.read(newsFirstPageProvider(guideCategory).notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final first = ref.watch(newsFirstPageProvider(guideCategory));
    final saved = ref.watch(savedGuidesProvider).value ?? const <NewsItem>[];
    final savedSlugs = {for (final s in saved) s.slug};
    final pager = first.value == null ? null : _pagerFor(first.value!.data);

    Future<void> open(NewsItem item) async {
      await context.push('/them/cam-nang/${item.slug}');
      ref.invalidate(savedGuidesProvider); // bài vừa mở đã được lưu
    }

    Widget card(NewsItem item) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
      child: NewsCard(item: item, saved: savedSlugs.contains(item.slug), onPressed: () => open(item)),
    );

    final all = <Widget>[
      if (pager != null) ...[
        if (pager.items.isEmpty) EmptyState(emptyNewsText(guideCategory), icon: LucideIcons.bookOpen),
        for (final item in pager.items) card(item),
        NewsPagerFooter(pager: pager, onRetry: () => _loadMore(pager)),
      ] else if (first.hasError)
        // Mất mạng lần đầu: vẫn còn nhóm bài đã lưu ở trên.
        ErrorRetry(onRetry: _refresh)
      else
        for (var i = 0; i < 3; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpace.cardGap),
            child: NewsCardSkeleton(),
          ),
    ];

    final offline = first.value?.offline ?? false;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (pager != null && nearEnd(n)) _loadMore(pager);
        return false;
      },
      child: RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.section),
          children: [
            if (offline) OfflineBanner(dataTime: first.value!.savedAt),
            const BackLink(label: 'Thêm', fallback: '/them'),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.card, AppSpace.screen, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(header: true, child: Text('Cẩm nang ứng phó', style: AppText.h1)),
                  const SizedBox(height: AppSpace.gap),
                  Text(
                    'Bài đã mở được lưu lại để đọc khi mất mạng.',
                    style: AppText.body.copyWith(color: AppColors.ink2),
                  ),
                  if (saved.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.card),
                    const _GroupTitle(icon: LucideIcons.wifiOff, title: 'Đọc được khi mất mạng'),
                    const SizedBox(height: AppSpace.cardGap),
                    for (final item in saved) card(item),
                    const SizedBox(height: AppSpace.cardGap),
                    const _GroupTitle(title: 'Tất cả bài'),
                  ],
                  const SizedBox(height: AppSpace.cardGap),
                  ...all,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({required this.title, this.icon});

  final String title;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: AppSize.icon, color: AppColors.ink2),
          const SizedBox(width: AppSpace.gap),
        ],
        Expanded(child: Text(title, style: AppText.h2)),
      ],
    ),
  );
}
