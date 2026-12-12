import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/app_switch_row.dart';
import '../../../core/widgets/app_tag.dart';
import '../../../core/widgets/pressable.dart';
import '../data/forecast_repository.dart';
import '../data/map_prefs.dart';
import '../data/map_repository.dart';
import '../domain/forecast.dart';
import '../domain/map_index.dart';
import 'map_sheets.dart';

/// Bảng lớp 3 thẻ (đặc tả mục 2, ảnh 06 và 07): Thiên tai, Nền, Đầu vào.
/// Chọn lớp lưới thì đóng bảng để thấy bản đồ; đổi nền và bật tắt lớp đối tượng thì bảng vẫn mở.
class LayerSheet extends ConsumerStatefulWidget {
  const LayerSheet({super.key, required this.viewTime, required this.offline, required this.onLayer});

  /// Giờ đang xem trên thanh thời gian: mức bên phải mỗi lớp là mức cao nhất trong xã ở giờ này.
  final DateTime viewTime;
  final bool offline;
  final ValueChanged<String> onLayer;

  @override
  ConsumerState<LayerSheet> createState() => _LayerSheetState();
}

class _LayerSheetState extends ConsumerState<LayerSheet> {
  int _tab = 0;

  static const _tabs = ['Thiên tai', 'Nền', 'Đầu vào'];

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(mapPrefsProvider).value ?? const MapPrefs();
    final cached = ref.watch(forecastIndexProvider).value;
    final index = cached?.data;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.screen, AppSpace.screen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader('Lớp bản đồ'),
            const SizedBox(height: AppSpace.cardGap),
            AppSegmented(options: _tabs, selected: _tab, onChanged: (i) => setState(() => _tab = i)),
            const SizedBox(height: AppSpace.cardGap),
            if (_tab == 1)
              _BaseTab(prefs: prefs)
            else if (widget.offline || index == null || index.gridVersion == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.section),
                child: Text(
                  widget.offline
                      ? 'Không có mạng. Lớp dự báo tạm ẩn.'
                      : (index == null ? 'Chưa tải được lớp dự báo.' : 'Lớp dự báo đang được chuẩn bị.'),
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(color: AppColors.muted),
                ),
              )
            else ...[
              for (final l in _tab == 0 ? hazardChoices(index) : inputLayers)
                _LayerRow(
                  label: l.label,
                  layer: index.layer(l.key),
                  input: _tab == 2,
                  selected: l.key == prefs.layer,
                  index: index,
                  viewTime: widget.viewTime,
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onLayer(l.key);
                  },
                ),
              const SizedBox(height: AppSpace.gap),
              Text(
                'Mức cao nhất trong xã ở giờ đang xem · cập nhật ${hhmmDdmm(index.now ?? cached!.savedAt)}',
                style: AppText.caption.copyWith(color: AppColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LayerRow extends StatelessWidget {
  const _LayerRow({
    required this.label,
    required this.layer,
    required this.input,
    required this.selected,
    required this.index,
    required this.viewTime,
    required this.onPressed,
  });

  final String label;
  final ForecastLayer? layer;
  final bool input;
  final bool selected;
  final ForecastIndex index;
  final DateTime viewTime;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = layer;
    final frames = l == null ? const [] : index.framesOf(l);
    final max = l == null || frames.isEmpty ? null : frames[index.frameAt(l, viewTime)].max[l.key];
    final level = l?.levelOf(max);

    final Widget trailing;
    if (l == null || max == null) {
      trailing = AppTag('Chưa có dữ liệu', background: AppColors.base200, foreground: AppColors.muted);
    } else if (input) {
      // Đầu vào là số đo: hiện giá trị lớn nhất kèm đơn vị.
      trailing = Text(
        '${fmtNum(max)} ${l.unit}',
        style: AppText.bodySm.copyWith(color: AppColors.ink2, fontWeight: FontWeight.w600),
      );
    } else {
      // Mức theo thang của lớp dự báo (`muc`), không phải cấp độ rủi ro theo bản tin.
      trailing = AppTag(
        level?.label ?? 'Dưới ngưỡng',
        background: AppColors.base200,
        foreground: AppColors.ink,
        dot: level?.color,
        large: true,
      );
    }

    return Pressable(
      onPressed: l == null ? null : onPressed,
      selected: selected,
      radius: AppRadius.control,
      builder: (context, pressed) => Container(
        constraints: const BoxConstraints(minHeight: AppSize.controlLg - 4),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gap, vertical: AppSpace.xs),
        decoration: BoxDecoration(
          color: selected || pressed ? AppColors.cham50 : null,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppText.body.copyWith(
                  color: l == null ? AppColors.muted : (selected ? AppColors.primary : AppColors.ink),
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(width: AppSpace.gap),
            Flexible(
              child: Align(alignment: Alignment.centerRight, child: trailing),
            ),
          ],
        ),
      ),
    );
  }
}

class _BaseTab extends ConsumerWidget {
  const _BaseTab({required this.prefs});
  final MapPrefs prefs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(mapPrefsProvider.notifier);
    final layers = ref.watch(geojsonLayersProvider);
    final shown = ref.watch(shownLayersProvider);
    // Lớp đối tượng theo nhóm của máy chủ, giữ thứ tự xuất hiện.
    final groups = <String, List<MapLayer>>{};
    for (final l in layers) {
      (groups[l.group] ??= []).add(l);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetGroupTitle('Bản đồ nền'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, b) in MapBase.values.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpace.gap),
              Expanded(
                child: _BaseTile(
                  base: b,
                  selected: prefs.base == b,
                  onPressed: () => notifier.change((p) => p.copyWith(base: b)),
                ),
              ),
            ],
          ],
        ),
        const SheetGroupTitle('Thời tiết'),
        AppSwitchRow(
          label: 'Thời tiết hiện tại',
          description: 'Icon và nhiệt độ tại các điểm đo',
          value: shown.contains(weatherLayerKey),
          onChanged: (on) => notifier.change((p) => p.withLayer(weatherLayerKey, on)),
        ),
        if (layers.isEmpty) ...[
          const SheetGroupTitle('Lớp đối tượng'),
          Text(
            'Chưa tải được danh sách lớp. Các lớp đã lưu vẫn hiện trên bản đồ.',
            style: AppText.bodySm.copyWith(color: AppColors.muted),
          ),
        ],
        for (final MapEntry(key: group, value: list) in groups.entries) ...[
          SheetGroupTitle(group.isEmpty ? 'Lớp khác' : group),
          for (final (i, l) in list.indexed) ...[
            if (i > 0) const Divider(),
            AppSwitchRow(
              label: l.label,
              // Lớp chưa có đối tượng: như web, không bật được.
              description: l.empty ? 'Chưa có dữ liệu' : null,
              value: shown.contains(l.key),
              onChanged: l.empty ? null : (on) => notifier.change((p) => p.withLayer(l.key, on)),
            ),
          ],
        ],
      ],
    );
  }
}

class _BaseTile extends StatelessWidget {
  const _BaseTile({required this.base, required this.selected, required this.onPressed});

  final MapBase base;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    selected: selected,
    semanticLabel: 'Bản đồ ${base.label.toLowerCase()}',
    builder: (context, pressed) => Column(
      children: [
        Container(
          height: AppSize.baseThumb,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: selected ? AppColors.primary : AppColors.line, width: selected ? 2 : 1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.control - 1),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _BaseThumb(base)),
                if (selected)
                  const Positioned(
                    top: AppSpace.xs,
                    right: AppSpace.xs,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      child: Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(LucideIcons.check, size: AppSize.chipIcon, color: AppColors.base100),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        Text(
          base.label,
          textAlign: TextAlign.center,
          style: AppText.chip.copyWith(
            color: selected ? AppColors.primary : AppColors.ink,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

/// Hình xem trước của bản đồ nền, vẽ tay (không tải ảnh).
class _BaseThumb extends CustomPainter {
  const _BaseThumb(this.base);
  final MapBase base;

  @override
  void paint(Canvas canvas, Size size) {
    switch (base) {
      case MapBase.road:
        canvas.drawColor(AppColors.base200, BlendMode.src);
        final road = Paint()
          ..color = AppColors.base100
          ..strokeWidth = 6;
        canvas
          ..drawLine(Offset(0, size.height * 0.9), Offset(size.width, size.height * 0.1), road)
          ..drawLine(Offset(size.width * 0.15, 0), Offset(size.width * 0.7, size.height), road);
      case MapBase.satellite:
        canvas.drawColor(AppColors.la700, BlendMode.src);
      case MapBase.terrain:
        canvas.drawColor(AppColors.la50, BlendMode.src);
        final line = Paint()
          ..color = AppColors.la400
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        final c = size.center(Offset.zero);
        for (var i = 1; i <= 3; i++) {
          canvas.drawOval(
            Rect.fromCenter(center: c, width: size.width * 0.28 * i, height: size.height * 0.24 * i),
            line,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_BaseThumb old) => old.base != base;
}
