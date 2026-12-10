import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/cached_loader.dart';
import '../../../core/data/providers.dart';
import '../../../core/network/json_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/text.dart';
import '../../../core/widgets/app_chip.dart';
import '../../../core/widgets/state_views.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../warnings/data/warning_repository.dart';
import '../../warnings/domain/warning.dart';
import '../../warnings/presentation/warning_card.dart';
import '../data/news_repository.dart';
import '../domain/news.dart';
import 'news_card.dart';
import 'news_pager.dart';
import 'search_field.dart';

/// Chuyên mục khi chưa có danh mục (mất mạng lần đầu): đúng thứ tự trong đặc tả.
const _fallbackCategories = [
  CodeName('canh-bao', 'Cảnh báo'),
  CodeName('du-bao', 'Dự báo'),
  CodeName('chi-dao', 'Chỉ đạo'),
  CodeName('bao-cao', 'Báo cáo'),
  CodeName('hoat-dong', 'Hoạt động'),
  CodeName('huong-dan', 'Cẩm nang'),
];

/// Câu khi chuyên mục chưa có tin.
String emptyNewsText(String? category) => switch (category) {
  'canh-bao' => 'Bản tin cảnh báo sẽ được đăng tại đây.',
  'du-bao' => 'Bản tin dự báo sẽ được đăng tại đây.',
  'chi-dao' => 'Văn bản chỉ đạo sẽ được đăng tại đây.',
  'bao-cao' => 'Văn bản báo cáo sẽ được đăng tại đây.',
  'hoat-dong' => 'Tin hoạt động sẽ được đăng tại đây.',
  'huong-dan' => 'Bài cẩm nang sẽ được đăng tại đây.',
  _ => 'Tin sẽ được đăng tại đây.',
};

/// Tab Tin (mục 4): ô tìm, chip chuyên mục, bản tin cảnh báo đứng đầu, thẻ tin, cuộn xuống thì tải thêm.
class NewsListPage extends ConsumerStatefulWidget {
  const NewsListPage({super.key});

  @override
  ConsumerState<NewsListPage> createState() => _NewsListPageState();
}

class _NewsListPageState extends ConsumerState<NewsListPage> {
  static const _debounce = Duration(milliseconds: 400);

  final _search = TextEditingController();
  Timer? _timer;
  String? _category;
  String _query = '';

  /// Kết quả tìm (không lưu bộ nhớ đệm): null khi không tìm.
  AsyncValue<NewsPage>? _searchFirst;
  NewsPager? _pager;

  CachedLoader get _loader => ref.read(cachedLoaderProvider);

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _selectCategory(String? category) {
    if (category == _category) return;
    setState(() {
      _category = category;
      _pager = null;
    });
    if (_query.isNotEmpty) _runSearch();
  }

  void _onQueryChanged(String text) {
    _timer?.cancel();
    _timer = Timer(_debounce, () => _setQuery(text));
  }

  void _setQuery(String text) {
    _timer?.cancel();
    final q = text.trim();
    if (q == _query) return;
    setState(() {
      _query = q;
      _pager = null;
      _searchFirst = null;
    });
    if (q.isNotEmpty) _runSearch();
  }

  Future<void> _runSearch() async {
    final category = _category, query = _query;
    setState(() {
      _searchFirst = const AsyncLoading();
      _pager = null;
    });
    AsyncValue<NewsPage> result;
    try {
      result = AsyncData(await fetchNewsPage(_loader, category: category, query: query));
    } on ApiException catch (e, s) {
      result = AsyncError(e, s);
    }
    if (mounted && category == _category && query == _query) setState(() => _searchFirst = result);
  }

  Future<void> _refresh() async {
    setState(() => _pager = null);
    if (_query.isNotEmpty) return _runSearch();
    await Future.wait([
      ref.read(newsFirstPageProvider(_category).notifier).refresh(),
      ref.read(warningsProvider.notifier).refresh(),
    ]);
  }

  /// Danh sách phân trang theo trang đầu hiện tại; trang đầu đổi (tải lại) thì bắt đầu lại.
  NewsPager _pagerFor(NewsPage first) {
    final p = _pager;
    if (p != null && identical(p.first, first)) return p;
    return _pager = NewsPager(_loader, first: first, category: _category, query: _query.isEmpty ? null : _query);
  }

  void _loadMore(NewsPager pager) => pager.next(() => setState(() {}), isCurrent: () => mounted && _pager == pager);

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(catalogProvider).value?.data.newsCategories ?? _fallbackCategories;
    final searching = _query.isNotEmpty;
    final browse = searching ? null : ref.watch(newsFirstPageProvider(_category));
    final first = searching ? _searchFirst : browse!.whenData((c) => c.data);
    final warnings = ref.watch(warningsProvider);
    final shown = _warningsFor(warnings.value?.data ?? const []);
    final offline = [browse?.value, warnings.value].whereType<Cached<Object>>().where((c) => c.offline);
    final pager = first?.value == null ? null : _pagerFor(first!.value!);

    void openNews(NewsItem item) => context.go('/tin-tuc/${item.slug}');

    final body = <Widget>[
      for (final w in shown) ...[
        WarningCard(warning: w, onPressed: () => context.go('/tin-tuc/canh-bao/${w.id}')),
        const SizedBox(height: AppSpace.cardGap),
      ],
      if (pager != null) ...[
        if (pager.items.isEmpty && shown.isEmpty)
          EmptyState(
            searching ? 'Không tìm thấy tin nào khớp “$_query”.' : emptyNewsText(_category),
            icon: searching ? LucideIcons.searchX : LucideIcons.fileText,
          ),
        for (final item in pager.items) ...[
          NewsCard(item: item, onPressed: () => openNews(item)),
          const SizedBox(height: AppSpace.cardGap),
        ],
        NewsPagerFooter(pager: pager, onRetry: () => _loadMore(pager)),
      ] else if (first is AsyncError)
        ErrorRetry(onRetry: _refresh)
      else
        for (var i = 0; i < 3; i++) ...[const NewsCardSkeleton(), const SizedBox(height: AppSpace.cardGap)],
    ];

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
            if (offline.isNotEmpty)
              OfflineBanner(dataTime: offline.map((c) => c.savedAt).reduce((a, b) => a.isBefore(b) ? a : b)),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.card, AppSpace.screen, AppSpace.cardGap),
              child: Semantics(header: true, child: Text('Tin và cảnh báo', style: AppText.h1)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
              child: SearchField(
                controller: _search,
                hint: 'Tìm tin, văn bản',
                onChanged: _onQueryChanged,
                onSubmitted: _setQuery,
                onClear: () => _setQuery(''),
              ),
            ),
            const SizedBox(height: _aroundChips),
            _CategoryChips(categories: categories, selected: _category, onSelect: _selectCategory),
            const SizedBox(height: _aroundChips),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
            ),
          ],
        ),
      ),
    );
  }

  /// Bản tin đứng đầu danh sách: Tất cả chỉ hiện bản đang hiệu lực; Cảnh báo hiện mọi bản, đang hiệu lực trước.
  /// Đang tìm thì chỉ hiện bản khớp chữ tìm.
  List<Warning> _warningsFor(List<Warning> all) {
    final List<Warning> list = switch (_category) {
      null => all.where((w) => w.status == WarningStatus.active).toList(),
      'canh-bao' => List.of(all),
      _ => <Warning>[],
    };
    list.sort((a, b) {
      final active = (b.status == WarningStatus.active ? 1 : 0) - (a.status == WarningStatus.active ? 1 : 0);
      if (active != 0) return active;
      final level = b.level.number - a.level.number;
      return level != 0 ? level : b.issuedAt.compareTo(a.issuedAt);
    });
    if (_query.isEmpty) return list;
    final q = foldVi(_query);
    return list.where((w) => foldVi('${w.type} ${w.title}').contains(q)).toList();
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.categories, required this.selected, required this.onSelect});

  final List<CodeName> categories;
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, String? code) => Builder(
      builder: (chipContext) => AppChip(
        label: label,
        selected: code == selected,
        onPressed: () {
          onSelect(code);
          // Chip vừa chọn trượt vào giữa dải.
          Scrollable.ensureVisible(chipContext, alignment: 0.5, duration: const Duration(milliseconds: 200));
        },
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
      child: Row(
        children: [
          chip('Tất cả', null),
          for (final c in categories) ...[const SizedBox(width: AppSpace.gap), chip(c.name, c.key)],
        ],
      ),
    );
  }
}

/// Hàng chip cao bằng vùng chạm 44, chip chỉ cao 36: trừ phần dư để khoảng trông thấy vẫn là 12.
const _aroundChips = AppSpace.cardGap - (AppSize.touch - AppSize.chip) / 2;
