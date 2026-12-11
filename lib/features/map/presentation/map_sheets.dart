import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/pressable.dart';

/// Mở bảng trượt của màn Bản đồ trong khung của tab (thanh tab vẫn hiện, bảng che thanh thời gian).
/// [dim]: phủ mờ bản đồ (bảng lớp); chi tiết điểm và chú giải để bản đồ sáng như ảnh 03, 04.
Future<T?> showMapSheet<T>(BuildContext context, {required WidgetBuilder builder, bool dim = false}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      barrierColor: dim ? null : Colors.transparent,
      builder: builder,
    );

/// Dòng tiêu đề của bảng: chữ h2 và nút đóng 44.
class SheetHeader extends StatelessWidget {
  const SheetHeader(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(title, style: AppText.h2)),
              if (subtitle != null) Text(subtitle!, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
            ],
          ),
        ),
      ),
      Pressable(
        onPressed: () => Navigator.of(context).pop(),
        semanticLabel: 'Đóng',
        builder: (context, pressed) => Container(
          width: AppSize.touch,
          height: AppSize.touch,
          decoration: BoxDecoration(
            color: pressed ? AppColors.cham50 : null,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: const Icon(LucideIcons.x, size: AppSize.iconInBox, color: AppColors.ink),
        ),
      ),
    ],
  );
}

/// Tiêu đề nhóm trong bảng (14, đậm vừa, màu ink-2).
class SheetGroupTitle extends StatelessWidget {
  const SheetGroupTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.cardGap, bottom: AppSpace.gap),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppText.fieldLabel.copyWith(color: AppColors.ink2, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
