import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../warnings/domain/warning.dart';
import '../../weather/presentation/weather_widgets.dart';

/// Dải cảnh báo đầu Trang chủ: màu theo cấp cao nhất, có nhiều bản tin thì ghi "+N bản tin khác".
class WarningBanner extends StatelessWidget {
  const WarningBanner({super.key, required this.warnings, required this.onView});

  /// Bản tin đang hiệu lực, cấp cao nhất đứng đầu.
  final List<Warning> warnings;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final w = warnings.first;
    final cap = w.level;
    final more = warnings.length - 1;
    final ink = cap.ink;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          w.shortType,
          style: AppText.h3.copyWith(color: ink),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        // Khu vực nằm ở dòng cấp để luôn hiện đủ khi tiêu đề bị cắt.
        Text(
          [cap.label, ?w.areaText, if (w.issuedAt case final t?) 'phát ${hhmm(t)}'].join(' · '),
          style: AppText.bodySm.copyWith(color: ink),
        ),
        if (more > 0)
          Text(
            '+$more bản tin khác',
            style: AppText.bodySm.copyWith(color: ink, fontWeight: FontWeight.w700),
          ),
      ],
    );
    final view = AppButton(
      label: 'Xem',
      variant: AppButtonVariant.outline,
      size: AppButtonSize.small,
      semanticLabel: 'Xem bản tin ${w.shortType}',
      onPressed: onView,
    );
    final icon = Padding(
      padding: const EdgeInsets.only(top: AppSpace.xs),
      child: Icon(LucideIcons.triangleAlert, size: AppSize.icon, color: ink),
    );
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            icon,
            const SizedBox(width: AppSpace.gap),
            Expanded(
              child: largeText(context)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        text,
                        const SizedBox(height: AppSpace.gap),
                        view,
                      ],
                    )
                  : text,
            ),
            if (!largeText(context)) ...[const SizedBox(width: AppSpace.gap), view],
          ],
        ),
      ),
    );
  }
}
