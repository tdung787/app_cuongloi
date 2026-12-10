import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'app_button.dart';

/// Khung xương lúc đang tải: khối màu base-200 đúng hình phần sẽ hiện.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.radius = AppRadius.badge});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: AppColors.base200, borderRadius: BorderRadius.circular(radius)),
  );
}

/// Trống: khối nền base-200, chữ muted, câu nói rõ chưa có gì.
class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.card),
    decoration: BoxDecoration(color: AppColors.base200, borderRadius: BorderRadius.circular(AppRadius.control)),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: AppText.body.copyWith(color: AppColors.muted),
    ),
  );
}

/// Mất mạng, có dữ liệu cũ: dải nền cap-1-soft kèm giờ của dữ liệu.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.dataTime});
  final DateTime dataTime;

  @override
  Widget build(BuildContext context) {
    String two(int n) => n.toString().padLeft(2, '0');
    final t = dataTime;
    final when = '${two(t.hour)}:${two(t.minute)}, ${two(t.day)}/${two(t.month)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: CapLevel.c1.soft, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(LucideIcons.wifiOff, size: 18, color: CapLevel.c1.ink),
          ),
          const SizedBox(width: AppSpace.gap),
          Expanded(
            child: Text(
              'Không có mạng. Đang xem dữ liệu lúc $when.',
              style: AppText.bodySm.copyWith(color: CapLevel.c1.ink, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mất mạng hoặc lỗi máy chủ, chưa có dữ liệu: câu báo lỗi và nút "Thử lại".
class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, this.message = 'Chưa tải được dữ liệu. Kiểm tra kết nối mạng.', required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpace.card),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(LucideIcons.wifiOff, size: AppSize.iconInBox, color: AppColors.muted),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: AppColors.ink2),
        ),
        const SizedBox(height: 12),
        AppButton(label: 'Thử lại', icon: LucideIcons.refreshCw, variant: AppButtonVariant.outline, onPressed: onRetry),
      ],
    ),
  );
}
