import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Nhãn nhỏ bo 8: nhãn cấp, trạng thái phản ánh, nhãn phụ (ngày, thôn, chuyên mục), nhãn "Mới".
class AppTag extends StatelessWidget {
  const AppTag(
    this.text, {
    super.key,
    required this.background,
    required this.foreground,
    this.dot,
    this.border = false,
    this.large = false,
    this.strong = false,
  });

  /// Nhãn cấp nền nhạt có chấm màu đặc; [solid] = nhãn đặc.
  factory AppTag.cap(CapLevel cap, {Key? key, bool solid = false}) => AppTag(
    cap.label,
    key: key,
    background: solid ? cap.solid : cap.soft,
    foreground: solid ? cap.onSolid : cap.ink,
    dot: solid ? null : cap.solid,
    large: true,
    strong: true,
  );

  /// Nhãn phụ: ngày, tên thôn, chuyên mục.
  const AppTag.sub(this.text, {super.key})
    : background = AppColors.la50,
      foreground = AppColors.la700,
      dot = null,
      border = false,
      large = false,
      strong = false;

  /// Tin đăng trong 24 giờ. Không dùng đỏ vì trùng cấp 3.
  const AppTag.isNew({super.key})
    : text = 'Mới',
      background = AppColors.cham50,
      foreground = AppColors.primary,
      dot = null,
      border = false,
      large = false,
      strong = false;

  /// Bài đã lưu để đọc khi mất mạng.
  const AppTag.saved({super.key})
    : text = 'Đã lưu',
      background = AppColors.cham50,
      foreground = AppColors.primary,
      dot = null,
      border = false,
      large = false,
      strong = false;

  final String text;
  final Color background;
  final Color foreground;
  final Color? dot;
  final bool border;

  /// Cỡ 14 (nhãn cấp, trạng thái) thay vì 12 (nhãn phụ).
  final bool large;

  /// Chữ 600: nhãn cấp (kể cả bản xám khi hết hiệu lực) và nhãn trạng thái phản ánh.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: AppSpace.gap, vertical: large ? 3 : 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.badge),
        border: border ? Border.all(color: AppColors.line) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: AppSize.dot,
              height: AppSize.dot,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              style: (strong ? AppText.capBadge : (large ? AppText.badge : AppText.tag)).copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}
