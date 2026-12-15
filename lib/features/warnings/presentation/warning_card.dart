import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_tag.dart';
import '../../../core/widgets/pressable.dart';
import '../domain/warning.dart';

/// Thẻ bản tin cảnh báo trong danh sách Tin: viền trái 4 màu cấp, nhãn cấp, khu vực và thời hạn hiệu lực.
/// Bản tin hết hiệu lực hoặc đã thu hồi: viền và nhãn xám, ghi trạng thái.
class WarningCard extends StatelessWidget {
  const WarningCard({super.key, required this.warning, required this.onPressed});

  final Warning warning;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final w = warning;
    final active = w.status == WarningStatus.active;
    final validity = switch (w.status) {
      WarningStatus.active when w.validTo != null => 'Hiệu lực đến ${hhmm(w.validTo!)} ${ddmm(w.validTo!)}',
      WarningStatus.active => 'Đang hiệu lực',
      // Chưa tới giờ hiệu lực: nhãn trung tính (mục 3.2 của docs/doi-chieu-api.md).
      WarningStatus.upcoming when w.validFrom != null => 'Hiệu lực từ ${hhmm(w.validFrom!)} ${ddmm(w.validFrom!)}',
      WarningStatus.upcoming => 'Chưa hiệu lực',
      WarningStatus.expired => 'Hết hiệu lực',
      WarningStatus.revoked => w.revokedAt == null ? 'Đã thu hồi' : 'Đã thu hồi lúc ${hhmmDdmm(w.revokedAt!)}',
    };
    final issued = w.issuedAt == null ? null : 'Phát ${hhmmDdmm(w.issuedAt!)}';
    final detail = [?w.areaText, validity].join(' · ');
    return Pressable(
      onPressed: onPressed,
      radius: AppRadius.card,
      semanticLabel: [w.level.label, w.title, ?w.areaText, validity, ?issued].join('. '),
      builder: (context, pressed) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: pressed ? AppColors.cham50 : AppColors.base100,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: active ? w.level.solid : AppColors.line,
                child: const SizedBox(width: AppSize.warningBorder),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.card),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpace.gap,
                        runSpacing: AppSpace.xs,
                        children: [
                          if (active)
                            AppTag.cap(w.level)
                          else
                            AppTag(
                              w.level.label,
                              background: AppColors.base200,
                              foreground: AppColors.muted,
                              large: true,
                              strong: true,
                            ),
                          if (issued != null) Text(issued, style: AppText.caption.copyWith(color: AppColors.muted)),
                        ],
                      ),
                      const SizedBox(height: AppSpace.gap),
                      Text(w.title, style: AppText.h3),
                      const SizedBox(height: AppSpace.xs),
                      Text(detail, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
