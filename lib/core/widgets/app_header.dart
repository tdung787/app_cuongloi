import 'dart:ui' show PathMetric;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'app_button.dart';
import 'pressable.dart';

const _appName = 'PCTT Cường Lợi';
const _subtitle = 'Thời tiết và cảnh báo';
const _emergency = 'Gọi khẩn cấp';

/// Thanh tiêu đề nền cham-900: cao 56; [compact] (màn Bản đồ) cao 48, bỏ dòng phụ, có nút tìm kiếm.
/// Bên phải luôn có nút đỏ "Gọi khẩn cấp".
/// Chữ to: bỏ dòng phụ trước, rồi nút khẩn cấp thành nút chỉ có icon 44 × 44, cuối cùng cắt tên app bằng "…".
class AppHeader extends StatelessWidget {
  const AppHeader({super.key, required this.onEmergency, this.compact = false, this.onSearch, this.onMarkLongPress});

  final VoidCallback onEmergency;
  final bool compact;
  final VoidCallback? onSearch;

  /// Nhấn giữ biểu tượng app (dùng để mở trang "Thành phần" ở bản debug).
  final VoidCallback? onMarkLongPress;

  static const _markGap = 8.0; // đo trên ảnh 04: tên app bắt đầu ở x = 56

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final height = compact ? Pending.mapHeader : AppSize.header;
    // Hai dòng chữ phải lọt trong thanh, chừa 6 trên dưới.
    final showSubtitle = !compact && scaler.scale(15) * 20 / 15 + scaler.scale(12) * 16 / 12 <= AppSize.header - 12;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: AppColors.cham900,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final buttons = compact && onSearch != null ? AppSize.touch : 0.0;
                  final room = constraints.maxWidth - AppSize.iconBox - _markGap - AppSpace.gap - buttons;
                  final fullButton =
                      16 + AppSize.iconInButton + AppSpace.gap + _width(_emergency, AppText.buttonSm, scaler) + 16;
                  final iconOnly = compact || _width(_appName, AppText.appName, scaler) + fullButton > room;

                  return Row(
                    children: [
                      GestureDetector(
                        onLongPress: onMarkLongPress,
                        child: Pending.headerMark ?? const _MarkPlaceholder(),
                      ),
                      const SizedBox(width: _markGap),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                _appName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.appName.copyWith(color: AppColors.base100),
                              ),
                            ),
                            if (showSubtitle)
                              Text(
                                _subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption.copyWith(color: AppColors.cham200),
                              ),
                          ],
                        ),
                      ),
                      if (compact && onSearch != null)
                        Pressable(
                          onPressed: onSearch,
                          semanticLabel: 'Tìm kiếm',
                          builder: (context, pressed) => Container(
                            width: AppSize.touch,
                            height: AppSize.touch,
                            decoration: BoxDecoration(
                              color: pressed ? AppColors.cham700 : null,
                              borderRadius: BorderRadius.circular(AppRadius.control),
                            ),
                            child: const Icon(LucideIcons.search, size: AppSize.icon, color: AppColors.base100),
                          ),
                        ),
                      const SizedBox(width: AppSpace.gap),
                      AppButton(
                        label: iconOnly ? null : _emergency,
                        icon: LucideIcons.phone,
                        semanticLabel: _emergency,
                        variant: AppButtonVariant.danger,
                        size: iconOnly ? AppButtonSize.normal : AppButtonSize.small,
                        onPressed: onEmergency,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  static double _width(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = painter.width;
    painter.dispose();
    return w;
  }
}

/// Ô nét đứt 32 giữ chỗ cho biểu tượng app (chờ quyết định 6).
class _MarkPlaceholder extends StatelessWidget {
  const _MarkPlaceholder();

  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size.square(AppSize.iconBox), painter: _DashedRRect());
}

class _DashedRRect extends CustomPainter {
  const _DashedRRect();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), const Radius.circular(AppRadius.badge)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.cham200;
    for (final PathMetric m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, d + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => false;
}
