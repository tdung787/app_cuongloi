import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../home/presentation/situation_card.dart' show openDirections;
import '../../map/data/shelter_repository.dart';
import '../../map/domain/map_point.dart';
import '../data/danger_repository.dart';

/// "Điểm sạt lở #122" thành "điểm sạt lở #122" để ghép giữa câu.
String pointPhrase(MapPoint p) => p.title.replaceRange(0, 1, p.title[0].toLowerCase());

/// Dải cảnh báo khi vị trí máy nằm trong vùng của điểm nguy hiểm (mục 19): nền và chữ theo cấp,
/// gồm loại thiên tai, tên điểm, khoảng cách, nút "Xem" (chi tiết điểm) và "Khu sơ tán" (chỉ đường tới khu gần nhất).
/// [floating]: nổi trên bản đồ (bo góc, có bóng); không thì trải ngang như dải bản tin trên Trang chủ.
class DangerStrip extends ConsumerWidget {
  const DangerStrip({super.key, required this.onView, this.floating = false, this.directions = openDirections});

  final void Function(MapPoint point) onView;
  final bool floating;
  final Future<bool> Function(double lat, double lon) directions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final danger = ref.watch(dangerProvider);
    final near = danger?.near;
    if (near == null) return const SizedBox.shrink();
    final cap = danger!.level!;
    final ink = cap.ink;

    Future<void> shelter() async {
      final nearest = await ref.read(nearestShelterProvider.future).catchError((_) => null);
      final ok = nearest != null && await directions(nearest.shelter.lat, nearest.shelter.lon);
      if (!ok && context.mounted) {
        showAppSnackBar(
          context,
          nearest == null ? 'Chưa có danh sách khu sơ tán. Thử lại khi có mạng.' : 'Không mở được ứng dụng bản đồ.',
        );
      }
    }

    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Icon(LucideIcons.triangleAlert, size: AppSize.icon, color: ink),
        ),
        const SizedBox(width: AppSpace.gap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bạn đang ở gần ${pointPhrase(near.point)}',
                style: AppText.body.copyWith(color: ink, fontWeight: FontWeight.w700),
              ),
              Text(
                // Điểm ngập chưa có mức chỉ thành điểm nguy hiểm nhờ bản tin: ghi loại thiên tai của bản tin.
                '${near.point.level == null ? danger.warning!.type : 'Nguy cơ ${near.point.level}'}'
                ' · cách khoảng ${fmtDistance(near.meters)}',
                style: AppText.bodySm.copyWith(color: ink),
              ),
              const SizedBox(height: AppSpace.gap),
              Wrap(
                spacing: AppSpace.gap,
                runSpacing: AppSpace.gap,
                children: [
                  AppButton(
                    label: 'Xem',
                    variant: AppButtonVariant.outline,
                    size: AppButtonSize.small,
                    semanticLabel: 'Xem ${near.point.title}',
                    onPressed: () => onView(near.point),
                  ),
                  AppButton(
                    label: 'Khu sơ tán',
                    icon: LucideIcons.tent,
                    variant: AppButtonVariant.outline,
                    size: AppButtonSize.small,
                    semanticLabel: 'Chỉ đường tới khu sơ tán gần nhất',
                    onPressed: shelter,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    return Semantics(
      container: true,
      liveRegion: true,
      child: floating
          ? Container(
              padding: const EdgeInsets.all(AppSpace.cardGap),
              decoration: BoxDecoration(
                color: cap.soft,
                border: Border.all(color: cap.solid),
                borderRadius: BorderRadius.circular(AppRadius.control),
                boxShadow: AppShadow.soft,
              ),
              child: content,
            )
          : Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen - AppSize.warningBorder,
                AppSpace.cardGap,
                AppSpace.screen,
                AppSpace.cardGap,
              ),
              decoration: BoxDecoration(
                color: cap.soft,
                border: Border(
                  left: BorderSide(color: cap.solid, width: AppSize.warningBorder),
                ),
              ),
              child: content,
            ),
    );
  }
}
