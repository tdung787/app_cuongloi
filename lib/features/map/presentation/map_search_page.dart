import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/pressable.dart';
import '../../permissions/permission_page.dart';
import '../data/map_prefs.dart';
import '../data/map_repository.dart';
import '../domain/map_point.dart';
import 'map_symbols.dart';

/// Mở ô tìm trên bản đồ (mục 11). Chọn một dòng thì màn Bản đồ bay tới đó qua [mapFocusProvider].
Future<void> openMapSearch(WidgetRef ref) async {
  final hit = await rootNavigatorKey.currentState?.push<MapSearchHit>(
    PageRouteBuilder(
      pageBuilder: (_, _, _) => const MapSearchPage(),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ),
  );
  if (hit != null) ref.read(mapFocusProvider.notifier).set(hit);
}

/// Ô tìm thay chỗ thanh tiêu đề, bàn phím mở ngay, nút "Huỷ" đóng ô tìm (ảnh 05, 10).
class MapSearchPage extends ConsumerStatefulWidget {
  const MapSearchPage({super.key});

  @override
  ConsumerState<MapSearchPage> createState() => _MapSearchPageState();
}

class _MapSearchPageState extends ConsumerState<MapSearchPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final points = ref.watch(mapPointsProvider);
    final hamlets = ref.watch(pointHamletsProvider);
    final q = _query.text.trim();
    final xom = ref.watch(layerGeojsonProvider('xom')).value?.data;
    final hits = searchMap(q, points.value ?? const [], hamlets: hamletsOf(xom));

    final Widget body;
    if (q.length < searchMinChars) {
      body = const SizedBox.shrink();
    } else if (points.isLoading && !points.hasValue) {
      body = const Padding(
        padding: EdgeInsets.all(AppSpace.section),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (hits.isEmpty) {
      body = _NoResult(failed: points.hasError && !points.hasValue);
    } else {
      body = ListView(
        padding: EdgeInsets.zero,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.cardGap, AppSpace.screen, AppSpace.gap),
            child: Semantics(
              liveRegion: true,
              child: Text('${hits.length} kết quả cho “$q”', style: AppText.caption.copyWith(color: AppColors.muted)),
            ),
          ),
          for (final h in hits) ...[
            switch (h) {
              PointHit(:final point) => _Row(
                symbol: PointSymbol(kind: point.kind, level: point.level),
                title: point.searchTitle,
                subtitle: [point.kind.label, hamlets[point.key]].whereType<String>().join(' · '),
                onPressed: () => Navigator.of(context).pop(h),
              ),
              HamletHit(:final name) => _Row(
                symbol: const Icon(LucideIcons.house, size: AppSize.icon, color: AppColors.primary),
                title: 'Thôn $name',
                subtitle: 'Thôn, xem cả thôn',
                onPressed: () => Navigator.of(context).pop(h),
              ),
              CoordHit(:final position) => _Row(
                symbol: const Icon(LucideIcons.mapPin, size: AppSize.icon, color: AppColors.primary),
                title: 'Đến toạ độ ${position.lat.toStringAsFixed(5)}, ${position.lon.toStringAsFixed(5)}',
                subtitle: 'Toạ độ',
                onPressed: () => Navigator.of(context).pop(h),
              ),
            },
            const Divider(),
          ],
        ],
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.base100,
        body: Column(
          children: [
            // Dải thanh trạng thái giữ màu thanh tiêu đề.
            Container(color: AppColors.cham900, height: MediaQuery.paddingOf(context).top),
            Container(
              height: Pending.mapHeader,
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.line)),
              ),
              padding: const EdgeInsets.only(left: AppSpace.xs),
              child: Row(
                children: [
                  const SizedBox(
                    width: AppSize.touch,
                    child: Icon(LucideIcons.search, size: AppSize.icon, color: AppColors.ink2),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _query,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.search,
                      style: AppText.body,
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        hintText: 'Tìm thôn, điểm, số hiệu, toạ độ',
                        hintStyle: AppText.body.copyWith(color: AppColors.muted),
                      ),
                    ),
                  ),
                  if (_query.text.isNotEmpty)
                    Pressable(
                      semanticLabel: 'Xoá chữ tìm',
                      onPressed: () => setState(_query.clear),
                      builder: (context, _) => const SizedBox.square(
                        dimension: AppSize.touch,
                        child: Icon(LucideIcons.x, size: AppSize.icon, color: AppColors.ink2),
                      ),
                    ),
                  Pressable(
                    onPressed: () => Navigator.of(context).pop(),
                    builder: (context, pressed) => Container(
                      constraints: const BoxConstraints(minWidth: AppSize.touch, minHeight: AppSize.touch),
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.cardGap),
                      alignment: Alignment.center,
                      child: Text('Huỷ', style: AppText.button.copyWith(color: AppColors.primary)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.symbol, required this.title, required this.subtitle, required this.onPressed});

  final Widget symbol;
  final String title;
  final String subtitle;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    radius: 0,
    builder: (context, pressed) => Container(
      constraints: const BoxConstraints(minHeight: AppSize.searchRow),
      color: pressed ? AppColors.cham50 : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen, vertical: AppSpace.xs),
      child: Row(
        children: [
          SizedBox(
            width: AppSize.mapPin,
            child: Center(child: symbol),
          ),
          const SizedBox(width: AppSpace.cardGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(fontWeight: FontWeight.w600, height: 22 / 16),
                ),
                Text(subtitle, style: AppText.caption.copyWith(color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _NoResult extends StatelessWidget {
  const _NoResult({required this.failed});
  final bool failed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpace.section, AppSpace.section, AppSpace.section, 0),
    child: Column(
      children: [
        const Icon(LucideIcons.search, size: AppSize.iconInBox, color: AppColors.ink2),
        const SizedBox(height: AppSpace.cardGap),
        Text(
          failed ? 'Chưa tải được danh sách điểm' : 'Không tìm thấy kết quả phù hợp',
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: AppSpace.gap),
        Text(
          failed ? 'Kiểm tra kết nối mạng rồi thử lại.' : 'Thử gõ số hiệu điểm, ví dụ “#122”, hoặc toạ độ.',
          textAlign: TextAlign.center,
          style: AppText.bodySm.copyWith(color: AppColors.ink2),
        ),
      ],
    ),
  );
}
