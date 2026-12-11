import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/state_views.dart';
import '../reports/data/report_repository.dart';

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

/// Tab Thêm tạm thời: lối vào phản ánh và Cẩm nang ứng phó.
/// shortcut: màn Thêm đầy đủ (mục 7) làm ở giai đoạn 6.
class MorePlaceholder extends ConsumerWidget {
  const MorePlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(reportsProvider).value?.outbox.length ?? 0;
    return ListView(
      padding: const EdgeInsets.all(AppSpace.screen),
      children: [
        Semantics(header: true, child: Text('Thêm', style: AppText.h1)),
        const SizedBox(height: AppSpace.cardGap),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.base100,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            children: [
              _MoreRow(icon: LucideIcons.megaphone, label: 'Gửi phản ánh', path: '/them/phan-anh'),
              const Divider(height: 1),
              _MoreRow(
                icon: LucideIcons.clipboardList,
                label: 'Phản ánh của tôi',
                path: '/them/phan-anh-cua-toi',
                count: waiting,
              ),
              const Divider(height: 1),
              _MoreRow(icon: LucideIcons.bookOpen, label: 'Cẩm nang ứng phó', path: '/them/cam-nang'),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.cardGap),
        const EmptyState('Các mục khác của tab Thêm làm ở giai đoạn 6.'),
      ],
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({required this.icon, required this.label, required this.path, this.count = 0});

  final IconData icon;
  final String label;
  final String path;

  /// Số phản ánh chờ gửi, chấm màu cap-1 (mục 12).
  final int count;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: () => context.go(path),
    radius: 0,
    semanticLabel: count == 0 ? label : '$label, $count phản ánh chờ gửi',
    builder: (context, pressed) => Container(
      color: pressed ? AppColors.cham50 : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.cardGap),
      child: Row(
        children: [
          Container(
            width: AppSize.iconBox,
            height: AppSize.iconBox,
            decoration: BoxDecoration(color: AppColors.cham50, borderRadius: BorderRadius.circular(AppRadius.badge)),
            child: Icon(icon, size: AppSize.icon, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpace.cardGap),
          Expanded(child: Text(label, style: AppText.body.copyWith(fontWeight: FontWeight.w500))),
          if (count > 0) ...[
            Container(
              constraints: const BoxConstraints(minWidth: AppSize.icon),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(color: CapLevel.c1.solid, borderRadius: BorderRadius.circular(AppSize.icon)),
              child: Text('$count', textAlign: TextAlign.center, style: AppText.tag.copyWith(color: AppColors.ink)),
            ),
            const SizedBox(width: AppSpace.gap),
          ],
          const Icon(LucideIcons.chevronRight, size: AppSize.icon, color: AppColors.ink2),
        ],
      ),
    ),
  );
}
