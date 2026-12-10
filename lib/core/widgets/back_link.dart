import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'pressable.dart';

/// Dòng "‹ Tin và cảnh báo" đầu màn con: quay lại màn trước, mở thẳng (deep link) thì về [fallback].
class BackLink extends StatelessWidget {
  const BackLink({super.key, required this.label, required this.fallback});

  final String label;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Pressable(
        onPressed: () => context.canPop() ? context.pop() : context.go(fallback),
        semanticLabel: 'Quay lại $label',
        radius: AppRadius.control,
        builder: (context, pressed) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen - AppSpace.xs, vertical: AppSpace.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.chevronLeft, size: AppSize.iconInButton, color: AppColors.primary),
              const SizedBox(width: AppSpace.xs),
              Text(label, style: AppText.button.copyWith(color: pressed ? AppColors.cham900 : AppColors.primary)),
            ],
          ),
        ),
      ),
    );
  }
}
