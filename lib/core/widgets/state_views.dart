import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../utils/format.dart';
import 'app_button.dart';

/// Khung xương lúc đang tải: khối màu base-200 đúng hình phần sẽ hiện.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = AppRadius.badge,
    this.color = AppColors.base200,
  });

  final double? width;
  final double height;
  final double radius;

  /// base-200 trong thẻ; trên nền màn hình (cũng base-200) thì dùng base-100, ví dụ chip.
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
  );
}

/// Khung xương đúng hình thẻ: thẻ trắng có viền, cao ít nhất [height], bên trong là các vạch base-200.
/// [media]: chiều cao khối chữ nhật ở đầu thẻ cho phần ảnh (ví dụ ảnh nền thẻ thời tiết).
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, required this.height, this.media});

  final double height;
  final double? media;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      constraints: BoxConstraints(minHeight: height),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.base100,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (media != null) SkeletonBox(height: media!, radius: 0),
          const Padding(
            padding: EdgeInsets.all(AppSpace.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(widthFactor: 0.4, child: SkeletonBox(height: AppSize.skeletonTitle)),
                SizedBox(height: AppSpace.cardGap),
                SkeletonBox(height: AppSize.skeletonLine),
                SizedBox(height: AppSpace.gap),
                FractionallySizedBox(widthFactor: 0.7, child: SkeletonBox(height: AppSize.skeletonLine)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Trống: khối nền base-200, chữ muted, câu nói rõ chưa có gì.
class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key, this.icon, this.action});
  final String message;

  /// Icon phía trên câu (ảnh 08: danh sách tin trống).
  final IconData? icon;

  /// Nút dưới câu, ví dụ "Gửi phản ánh" (ảnh 19).
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.section, vertical: AppSpace.section + AppSpace.gap),
    decoration: BoxDecoration(
      color: AppColors.base200,
      border: Border.all(color: AppColors.line),
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Column(
      children: [
        if (icon != null) ...[
          Icon(icon, size: AppSize.icon, color: AppColors.muted),
          const SizedBox(height: AppSpace.cardGap),
        ],
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: AppColors.muted),
        ),
        if (action != null) ...[const SizedBox(height: AppSpace.cardGap), action!],
      ],
    ),
  );
}

/// Mất mạng, có dữ liệu cũ: dải nền cap-1-soft kèm giờ của dữ liệu.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.dataTime});
  final DateTime dataTime;

  @override
  Widget build(BuildContext context) {
    final when = hhmmDdmm(dataTime);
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
