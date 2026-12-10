import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/state_views.dart';

/// Trang giữ chỗ cho tab chưa làm. Mỗi tab có màn thật ở giai đoạn ghi trong [stage].
class TabPlaceholder extends StatelessWidget {
  const TabPlaceholder({super.key, required this.title, required this.stage});

  final String title;
  final int stage;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpace.screen),
      children: [
        Semantics(header: true, child: Text(title, style: AppText.h1)),
        const SizedBox(height: AppSpace.cardGap),
        EmptyState('Màn này làm ở giai đoạn $stage.'),
      ],
    );
  }
}

/// Tab Thêm tạm thời: chỉ có lối vào Cẩm nang ứng phó.
/// shortcut: màn Thêm đầy đủ (mục 7) làm ở giai đoạn 6.
class MorePlaceholder extends StatelessWidget {
  const MorePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpace.screen),
      children: [
        Semantics(header: true, child: Text('Thêm', style: AppText.h1)),
        const SizedBox(height: AppSpace.cardGap),
        Pressable(
          onPressed: () => context.go('/them/cam-nang'),
          radius: AppRadius.card,
          semanticLabel: 'Cẩm nang ứng phó',
          builder: (context, pressed) => Container(
            padding: const EdgeInsets.all(AppSpace.card),
            decoration: BoxDecoration(
              color: pressed ? AppColors.cham50 : AppColors.base100,
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.bookOpen, size: AppSize.icon, color: AppColors.primary),
                const SizedBox(width: AppSpace.cardGap),
                Expanded(
                  child: Text('Cẩm nang ứng phó', style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                ),
                const Icon(LucideIcons.chevronRight, size: AppSize.icon, color: AppColors.ink2),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.cardGap),
        const EmptyState('Các mục khác của tab Thêm làm ở giai đoạn 6.'),
      ],
    );
  }
}
