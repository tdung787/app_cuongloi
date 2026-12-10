import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'pressable.dart';

enum AppButtonVariant { primary, secondary, outline, danger, text, map }

enum AppButtonSize {
  large(AppSize.controlLg),
  normal(AppSize.control),
  small(AppSize.controlSm);

  const AppButtonSize(this.height);
  final double height;
}

/// Nút theo đặc tả: 5 kiểu (chính, phụ, viền, nguy hiểm, chữ) và nút nổi trên bản đồ,
/// 3 cỡ 52/44/36. Không có [label] thì là nút vuông chỉ có icon, bắt buộc [semanticLabel].
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.normal,
    this.icon,
    this.semanticLabel,
    this.loading,
    this.loadingLabel = 'Đang gửi…',
  }) : assert(label != null || (icon != null && semanticLabel != null));

  final String? label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final String? semanticLabel;

  /// Đang gửi: giữ nguyên kích thước, hiện vòng xoay 18 kèm [loadingLabel], không bấm lần hai.
  /// null: nút không có trạng thái đang gửi, không giữ chỗ cho [loadingLabel] (nút hẹp như chữ).
  final bool? loading;
  final String loadingLabel;

  // (nền, nền khi nhấn, chữ, viền)
  (Color, Color, Color, Color?) get _colors => switch (variant) {
    AppButtonVariant.primary => (AppColors.primary, AppColors.cham900, AppColors.base100, null),
    AppButtonVariant.secondary => (AppColors.cham100, AppColors.cham50, AppColors.cham900, null),
    AppButtonVariant.outline => (AppColors.base100, AppColors.cham50, AppColors.primary, AppColors.line),
    AppButtonVariant.danger => (AppColors.error, CapLevel.c3.ink, AppColors.base100, null),
    AppButtonVariant.text => (Colors.transparent, AppColors.cham50, AppColors.primary, null),
    AppButtonVariant.map => (AppColors.base100, AppColors.cham50, AppColors.ink, null),
  };

  @override
  Widget build(BuildContext context) {
    final sending = loading ?? false;
    final enabled = onPressed != null && !sending;
    final (bg, bgPressed, fg, border) = _colors;
    final iconOnly = label == null;
    final textStyle = size == AppButtonSize.small ? AppText.buttonSm : AppText.button;
    final padH = iconOnly ? 0.0 : (variant == AppButtonVariant.text ? AppSpace.gap : 16.0);

    return Pressable(
      // Đang gửi vẫn cho trình đọc màn hình biết là nút, nhưng không bấm được.
      onPressed: enabled ? onPressed : null,
      // Luôn một nhãn, bỏ ngữ nghĩa phần con: lớp "Đang gửi…" ẩn làm hỏng cây ngữ nghĩa khi màn bị ẩn.
      semanticLabel: sending ? loadingLabel : (semanticLabel ?? label),
      builder: (context, pressed) {
        final disabled = onPressed == null; // đang gửi giữ màu bình thường, chỉ khoá bấm
        final color = disabled ? AppColors.muted : fg;
        final content = iconOnly
            ? Icon(icon, size: variant == AppButtonVariant.map ? AppSize.icon : AppSize.iconInButton, color: color)
            : _label(label!, icon, color, textStyle);

        return Container(
          constraints: BoxConstraints(minHeight: size.height, minWidth: iconOnly ? size.height : 0),
          padding: EdgeInsets.symmetric(horizontal: padH),
          // Không đặt alignment: Container sẽ giãn hết chỗ cha cho. Stack bên dưới tự căn giữa.
          decoration: BoxDecoration(
            color: disabled ? AppColors.base200 : (pressed ? bgPressed : bg),
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: disabled ? Border.all(color: AppColors.line) : (border == null ? null : Border.all(color: border)),
            boxShadow: variant == AppButtonVariant.map ? AppShadow.soft : null,
          ),
          // Giữ cả hai lớp trong Stack để chiều rộng không đổi khi chuyển sang "Đang gửi…".
          child: Stack(
            alignment: Alignment.center,
            children: [
              _keepSize(visible: !sending, child: content),
              if (!iconOnly && loading != null)
                _keepSize(
                  visible: sending,
                  child: _label(loadingLabel, null, color, textStyle, spinner: sending),
                ),
            ],
          ),
        );
      },
    );
  }

  // Ẩn nhưng giữ chỗ, và không để trình đọc màn hình đọc lớp đang ẩn.
  static Widget _keepSize({required bool visible, required Widget child}) =>
      Visibility(visible: visible, maintainSize: true, maintainAnimation: true, maintainState: true, child: child);

  /// [spinner] null: không có chỗ vòng xoay; false: giữ chỗ trống (không chạy hoạt ảnh khi ẩn).
  Widget _label(String text, IconData? icon, Color color, TextStyle style, {bool? spinner}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (spinner != null)
          SizedBox.square(
            dimension: AppSize.iconInButton,
            child: spinner ? CircularProgressIndicator(strokeWidth: 2, color: color) : null,
          )
        else if (icon != null)
          Icon(icon, size: AppSize.iconInButton, color: color),
        if (spinner != null || icon != null) const SizedBox(width: AppSpace.gap),
        Flexible(
          child: Text(
            text,
            style: style.copyWith(color: color),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
