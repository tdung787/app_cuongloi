import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/pressable.dart';
import '../catalog/data/catalog_repository.dart';
import '../emergency/emergency_sheet.dart';
import '../reports/data/report_repository.dart';

/// Bản đầu chưa có thông báo đẩy: ẩn mục "Cài đặt thông báo". Màn vẫn giữ ở /them/cai-dat-thong-bao, bật lại khi có.
const showNotificationSettings = false;

/// Tab Thêm (mục 7, ảnh 20).
class MorePage extends ConsumerWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(reportsProvider).value?.outbox.length ?? 0;
    final duty = ref.watch(catalogProvider).value?.data.dutyPhone;

    Future<void> callDuty() async {
      final ok = await dialNumber(duty!.number).catchError((_) => false);
      if (!ok && context.mounted) {
        showAppSnackBar(context, 'Không mở được ứng dụng gọi điện. Hãy bấm số ${duty.number} trên máy.');
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.gap, AppSpace.screen, AppSpace.screen),
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.base100,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            children: [
              const MyHamletRow(),
              const Divider(height: 1),
              const MoreRow(icon: LucideIcons.megaphone, label: 'Gửi phản ánh', path: '/them/phan-anh'),
              const Divider(height: 1),
              MoreRow(
                icon: LucideIcons.clipboardList,
                label: 'Phản ánh của tôi',
                path: '/them/phan-anh-cua-toi',
                count: waiting,
              ),
              const Divider(height: 1),
              const MoreRow(icon: LucideIcons.bot, label: 'Hỏi trợ lý AI', path: '/them/tro-ly', green: true),
              const Divider(height: 1),
              const MoreRow(icon: LucideIcons.bookOpen, label: 'Cẩm nang ứng phó', path: '/them/cam-nang'),
              const Divider(height: 1),
              const MoreRow(icon: LucideIcons.images, label: 'Thư viện ảnh', path: '/them/anh-video'),
              const Divider(height: 1),
              const MoreRow(icon: LucideIcons.video, label: 'Video', path: '/them/anh-video?tab=video'),
              if (showNotificationSettings) ...[
                const Divider(height: 1),
                const MoreRow(icon: LucideIcons.bell, label: 'Cài đặt thông báo', path: '/them/cai-dat-thong-bao'),
              ],
              const Divider(height: 1),
              const MoreRow(icon: LucideIcons.info, label: 'Giới thiệu', path: '/them/gioi-thieu'),
            ],
          ),
        ),
        // Chỉ hiện khi xã cung cấp số trực ban.
        if (duty != null) ...[
          const SizedBox(height: AppSpace.cardGap),
          AppButton(
            label: 'Gọi trực ban xã',
            icon: LucideIcons.phone,
            variant: AppButtonVariant.danger,
            size: AppButtonSize.large,
            semanticLabel: 'Gọi trực ban xã, số ${duty.number}',
            onPressed: callDuty,
          ),
        ],
      ],
    );
  }
}

/// Dòng "Thôn của bạn" kèm nút "Đổi" (đầu tab Thêm và màn Cài đặt thông báo).
class MyHamletRow extends ConsumerWidget {
  const MyHamletRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(myHamletProvider).value;
    final hamlets = ref.watch(catalogProvider).value?.data.hamlets ?? const [];
    final name = hamlets.where((h) => h.id == id).firstOrNull?.name;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.card, AppSpace.gap, AppSpace.cardGap, AppSpace.gap),
      child: Row(
        children: [
          const Icon(LucideIcons.mapPin, size: AppSize.iconInBox, color: AppColors.ink2),
          const SizedBox(width: AppSpace.cardGap + AppSpace.xs),
          Expanded(
            child: Semantics(
              label: name == null ? 'Chưa chọn thôn của bạn' : 'Thôn của bạn: $name',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Thôn của bạn', style: AppText.bodySm.copyWith(color: AppColors.muted)),
                  Text(
                    name ?? 'Chưa chọn',
                    style: name == null
                        ? AppText.body.copyWith(color: AppColors.muted)
                        : AppText.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpace.gap),
          AppButton(
            label: name == null ? 'Chọn' : 'Đổi',
            semanticLabel: name == null ? 'Chọn thôn' : 'Đổi thôn',
            variant: AppButtonVariant.outline,
            size: AppButtonSize.small,
            onPressed: () => context.go('/them/thon'),
          ),
        ],
      ),
    );
  }
}

class MoreRow extends StatelessWidget {
  const MoreRow({
    super.key,
    required this.icon,
    required this.label,
    required this.path,
    this.count = 0,
    this.green = false,
  });

  final IconData icon;
  final String label;
  final String path;

  /// Số phản ánh chờ gửi, chấm màu cap-1 (mục 12).
  final int count;

  /// Ô icon nền lá (trợ lý AI, ảnh 20).
  final bool green;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: () => context.go(path),
    radius: 0,
    semanticLabel: count == 0 ? label : '$label, $count phản ánh chờ gửi',
    builder: (context, pressed) => Container(
      color: pressed ? AppColors.cham50 : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.cardGap, vertical: AppSpace.gap),
      child: Row(
        children: [
          Container(
            width: AppSize.iconBox,
            height: AppSize.iconBox,
            decoration: BoxDecoration(
              color: green ? AppColors.la50 : AppColors.cham50,
              borderRadius: BorderRadius.circular(AppRadius.badge),
            ),
            child: Icon(icon, size: AppSize.icon, color: green ? AppColors.la700 : AppColors.primary),
          ),
          const SizedBox(width: AppSpace.cardGap + AppSpace.xs),
          Expanded(
            child: Text(label, style: AppText.body.copyWith(fontWeight: FontWeight.w500)),
          ),
          if (count > 0) ...[
            Container(
              constraints: const BoxConstraints(minWidth: AppSize.icon),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(color: CapLevel.c1.solid, borderRadius: BorderRadius.circular(AppSize.icon)),
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: AppText.tag.copyWith(color: AppColors.ink),
              ),
            ),
            const SizedBox(width: AppSpace.gap),
          ],
          const Icon(LucideIcons.chevronRight, size: AppSize.icon, color: AppColors.ink2),
        ],
      ),
    ),
  );
}
