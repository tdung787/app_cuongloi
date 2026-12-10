import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'pressable.dart';

/// Chip cao 36, vùng chạm 44, bo tròn hẳn. [floating] = chip nổi trên bản đồ (có bóng nhẹ).
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.icon,
    this.floating = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.base100 : AppColors.ink;
    return Pressable(
      onPressed: onPressed,
      selected: selected,
      radius: AppSize.chip / 2,
      builder: (context, pressed) => Container(
        constraints: const BoxConstraints(minHeight: AppSize.chip),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: ShapeDecoration(
          shape: StadiumBorder(side: selected ? BorderSide.none : const BorderSide(color: AppColors.line)),
          color: selected
              ? (pressed ? AppColors.cham900 : AppColors.primary)
              : (pressed ? AppColors.cham50 : AppColors.base100),
          shadows: floating ? AppShadow.soft : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: AppSize.chipIcon, color: fg), const SizedBox(width: 6)],
            Flexible(
              child: Text(label, style: AppText.chip.copyWith(color: fg)),
            ),
          ],
        ),
      ),
    );
  }
}
