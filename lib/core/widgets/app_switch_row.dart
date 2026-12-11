import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'pressable.dart';

/// Dòng có công tắc 52 × 32; vùng chạm là cả dòng. Màu công tắc nằm ở switchTheme.
class AppSwitchRow extends StatelessWidget {
  const AppSwitchRow({super.key, required this.label, required this.value, required this.onChanged, this.description});

  final String label;

  /// Dòng giải thích nhỏ dưới nhãn (màn Cài đặt thông báo).
  final String? description;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Pressable(
      onPressed: enabled ? () => onChanged!(!value) : null,
      toggled: value,
      radius: AppRadius.badge,
      builder: (context, pressed) => ColoredBox(
        color: pressed ? AppColors.cham50 : Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: description == null
                          ? AppText.body.copyWith(color: enabled ? AppColors.ink : AppColors.muted)
                          : AppText.body.copyWith(
                              color: enabled ? AppColors.ink : AppColors.muted,
                              fontWeight: FontWeight.w500,
                            ),
                    ),
                    if (description != null) Text(description!, style: AppText.bodySm.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Dòng đã lo việc bấm và đọc, công tắc chỉ để nhìn.
              ExcludeSemantics(
                child: IgnorePointer(
                  child: Switch(value: value, onChanged: enabled ? (_) {} : null),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
