import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/app_tag.dart';
import '../../../core/widgets/pressable.dart';
import '../../home/presentation/situation_card.dart';
import '../../media/presentation/album_page.dart';
import '../../media/presentation/media_widgets.dart';
import '../domain/map_point.dart';
import 'map_sheets.dart';

/// Phần chiều cao bản đồ bảng chi tiết che khi mới mở.
const pointSheetSize = 0.62;

/// Bảng chi tiết điểm: mở nửa màn hình, kéo lên được toàn màn hình (đặc tả mục 2, ảnh 03 và 08).
Future<void> showPointSheet(BuildContext context, MapPoint point, {String? hamlet}) => showMapSheet<void>(
  context,
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: pointSheetSize,
    minChildSize: 0.3,
    maxChildSize: 1,
    snap: true,
    snapSizes: const [pointSheetSize],
    builder: (context, controller) => PointDetail(point: point, hamlet: hamlet, controller: controller),
  ),
);

class PointDetail extends StatelessWidget {
  const PointDetail({super.key, required this.point, this.hamlet, this.controller});

  final MapPoint point;
  final String? hamlet;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final p = point;
    final subtitle = [hamlet, p.place].whereType<String>().join(' · ');
    final shelter = p.kind == PointKind.shelter;
    final photos = p.photos;
    // Chữ to: ba cột không đủ chỗ, xếp thành một cột.
    final wide = MediaQuery.textScalerOf(context).scale(16) / 16 <= AppSize.barTextScaleMax;

    final top = <(String, String?)>[
      if (shelter) ...[
        ('Sức chứa', p.capacity == null ? null : '${fmtCount(p.capacity!)} người'),
        ('Người phụ trách', p.keeper),
        ('Điện thoại', p.phone),
      ] else ...[
        ('Taluy', p.slope),
        ('Độ dốc', p.gradient),
        ('Lớp phủ', p.cover),
      ],
    ].where((f) => f.$2 != null).toList();
    final rows = <(String, String?)>[
      ('Hiện trạng', p.status),
      if (!shelter) ('Đối tượng ảnh hưởng', p.affected),
    ].where((f) => f.$2 != null).toList();
    final empty = top.isEmpty && rows.isEmpty && photos.isEmpty && p.note == null;

    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.screen, AppSpace.screen),
            children: [
              SheetHeader(p.title, subtitle: subtitle.isEmpty ? null : subtitle),
              const SizedBox(height: AppSpace.cardGap),
              if (p.level != null || p.surveyedAt != null)
                Wrap(
                  spacing: AppSpace.gap,
                  runSpacing: AppSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (p.level case final level?) _RiskTag(level),
                    Text(
                      p.surveyedAt == null ? 'Theo khảo sát' : 'Theo khảo sát ${ddmmyyyy(p.surveyedAt!)}',
                      style: AppText.caption.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              if (p.outsideCommune) ...[
                const SizedBox(height: AppSpace.cardGap),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.cardGap, vertical: AppSpace.gap),
                  decoration: BoxDecoration(
                    color: CapLevel.c1.soft,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Text(
                    'Nằm ngoài ranh giới xã. Toạ độ đang chờ kiểm tra lại.',
                    style: AppText.bodySm.copyWith(color: CapLevel.c1.ink, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
              if (top.isNotEmpty) ...[
                const SizedBox(height: AppSpace.cardGap),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, f) in top.indexed) ...[
                        if (i > 0) const SizedBox(width: AppSpace.cardGap),
                        Expanded(child: _Field(f.$1, f.$2!)),
                      ],
                      for (var i = top.length; i < 3; i++) ...[const SizedBox(width: AppSpace.cardGap), const Spacer()],
                    ],
                  )
                else
                  for (final f in top) _Field(f.$1, f.$2!),
              ],
              for (final f in rows) ...[const SizedBox(height: AppSpace.cardGap), _Field(f.$1, f.$2!)],
              if (photos.isNotEmpty) ...[
                const SizedBox(height: AppSpace.section),
                Semantics(
                  header: true,
                  child: Text(
                    '${shelter ? 'Ảnh' : 'Ảnh khảo sát'} (${photos.length})',
                    style: AppText.fieldLabel.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: AppSpace.gap),
                SizedBox(
                  height: AppSize.photoStrip,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: photos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: AppSpace.gap),
                    itemBuilder: (context, i) => Pressable(
                      onPressed: () => showPhotoViewer(photos, i),
                      semanticLabel: 'Ảnh ${i + 1} trên ${photos.length}, xem toàn màn hình',
                      radius: AppRadius.control,
                      builder: (context, pressed) => ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.control),
                        child: AspectRatio(
                          aspectRatio: 4 / 3,
                          child: NetImage(photos[i].thumb, dim: pressed),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (p.note != null) ...[const SizedBox(height: AppSpace.section), _Field('Ghi chú', p.note!, long: true)],
              const SizedBox(height: AppSpace.cardGap),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpace.gap,
                children: [
                  _Field('Toạ độ', coordText(p.position)),
                  AppButton(
                    label: 'Sao chép toạ độ',
                    icon: LucideIcons.copy,
                    variant: AppButtonVariant.text,
                    size: AppButtonSize.small,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: coordText(p.position)));
                      if (context.mounted) showAppSnackBar(context, 'Đã sao chép toạ độ.');
                    },
                  ),
                ],
              ),
              if (empty) ...[
                const SizedBox(height: AppSpace.cardGap),
                Text('Chưa có thông tin khảo sát.', style: AppText.body.copyWith(color: AppColors.muted)),
              ],
            ],
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            color: AppColors.base100,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.cardGap, AppSpace.screen, AppSpace.cardGap),
          child: SizedBox(
            width: double.infinity,
            child: AppButton(
              label: 'Chỉ đường',
              icon: LucideIcons.navigation,
              size: AppButtonSize.large,
              onPressed: () async {
                if (!await openDirections(p.lat, p.lon) && context.mounted) {
                  showAppSnackBar(context, 'Không mở được ứng dụng bản đồ trên máy.');
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// "Mức nguy cơ: Cao": nền nhạt và chữ của cấp cảnh báo cùng màu, chấm màu của điểm.
class _RiskTag extends StatelessWidget {
  const _RiskTag(this.level);
  final String level;

  @override
  Widget build(BuildContext context) {
    final cap = Pending.pointRiskCap[level];
    return AppTag(
      'Mức nguy cơ: $level',
      background: cap?.soft ?? AppColors.base200,
      foreground: cap?.ink ?? AppColors.ink2,
      dot: Pending.pointRisk[level]?.color,
      large: true,
      strong: true,
    );
  }
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value, {this.long = false});

  final String label;
  final String value;

  /// Đoạn dài (ghi chú): chữ thường, dòng thoáng.
  final bool long;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.bodySm.copyWith(color: AppColors.muted)),
        const SizedBox(height: 2),
        Text(value, style: long ? AppText.body : AppText.body.copyWith(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

/// Toạ độ như web khi sao chép: "vĩ độ, kinh độ", 6 chữ số thập phân (dưới 1 m).
String coordText(LatLon p) => '${p.lat.toStringAsFixed(6)}, ${p.lon.toStringAsFixed(6)}';
