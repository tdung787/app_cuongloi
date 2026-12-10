import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'pressable.dart';

/// Nút chọn một trong vài đoạn (Theo giờ / 7 ngày; 24 giờ / 48 giờ / 3 ngày).
/// Rãnh base-200, đoạn đang chọn nền trắng chữ primary.
class AppSegmented extends StatelessWidget {
  const AppSegmented({super.key, required this.options, required this.selected, required this.onChanged});

  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AppColors.base200, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: Pressable(
                onPressed: () => onChanged(i),
                selected: i == selected,
                semanticLabel: options[i],
                radius: AppRadius.control,
                // Vùng chạm 44 phủ cả rãnh; đoạn chọn vẽ thụt vào 4 nên rãnh nhìn cao 44.
                builder: (context, pressed) => Container(
                  margin: const EdgeInsets.all(AppSpace.xs),
                  constraints: const BoxConstraints(minHeight: AppSize.touch - 2 * AppSpace.xs),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.gap, vertical: AppSpace.xs),
                  decoration: i == selected
                      ? BoxDecoration(
                          color: AppColors.base100,
                          borderRadius: BorderRadius.circular(AppRadius.badge),
                          boxShadow: AppShadow.soft,
                        )
                      : null,
                  child: Text(
                    options[i],
                    textAlign: TextAlign.center,
                    style: AppText.chip.copyWith(
                      color: i == selected ? AppColors.primary : AppColors.ink2,
                      fontWeight: i == selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
