import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Ô nhập: cao 44 (nhiều dòng tối thiểu 120), đệm ngang 12, bo 10, viền line.
/// Nhãn 14/500 ink-2 phía trên; gợi ý 12 muted hoặc dòng lỗi 14 error kèm icon 16 phía dưới.
/// Đang gõ: viền 2 primary. Lỗi: viền 2 error.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.placeholder,
    this.helper,
    this.error,
    this.multiline = false,
    this.maxLength,
    this.keyboardType,
    this.enabled = true,
    this.readOnly = false,
    this.onTap,
    this.suffixIcon,
    this.focusNode,
    this.required = false,
  });

  final String label;
  final TextEditingController? controller;
  final String? placeholder;
  final String? helper;

  /// Có giá trị thì ô ở trạng thái lỗi và hiện câu này dưới ô.
  final String? error;
  final bool multiline;

  /// Có giá trị thì dưới ô hiện "72/3000 ký tự".
  final int? maxLength;
  final TextInputType? keyboardType;
  final bool enabled;

  /// Dùng [readOnly] + [onTap] + [suffixIcon] cho ô chọn (ví dụ chọn thôn).
  final bool readOnly;
  final VoidCallback? onTap;
  final IconData? suffixIcon;
  final FocusNode? focusNode;

  /// Ô bắt buộc: nhãn có dấu * màu error.
  final bool required;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late final TextEditingController _own = TextEditingController();
  TextEditingController get _controller => widget.controller ?? _own;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.control),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) {
    final hasError = widget.error != null;
    final idle = hasError ? _border(AppColors.error, 2) : _border(AppColors.line, 1);
    final fg = widget.enabled ? AppColors.ink : AppColors.muted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Gộp nhãn với ô để trình đọc màn hình đọc "Số điện thoại, ô nhập".
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              fieldLabel(widget.label, required: widget.required),
              const SizedBox(height: 6),
              TextField(
                controller: _controller,
                focusNode: widget.focusNode,
                enabled: widget.enabled,
                readOnly: widget.readOnly,
                onTap: widget.onTap,
                keyboardType: widget.multiline ? TextInputType.multiline : widget.keyboardType,
                minLines: widget.multiline ? 4 : 1,
                maxLines: widget.multiline ? null : 1,
                maxLength: widget.maxLength,
                buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
                style: AppText.body.copyWith(color: fg),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.placeholder,
                  hintStyle: AppText.body.copyWith(color: AppColors.muted),
                  filled: true,
                  fillColor: widget.enabled ? AppColors.base100 : AppColors.base200,
                  // (44 - dòng 26) / 2 = 9; ô nhiều dòng 4 dòng ≈ 120.
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  constraints: BoxConstraints(minHeight: widget.multiline ? AppSize.textAreaMin : AppSize.control),
                  suffixIcon: widget.suffixIcon == null ? null : Icon(widget.suffixIcon, size: AppSize.icon, color: fg),
                  enabledBorder: idle,
                  disabledBorder: _border(AppColors.line, 1),
                  focusedBorder: _border(hasError ? AppColors.error : AppColors.primary, 2),
                ),
              ),
            ],
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            // liveRegion: trình đọc màn hình đọc câu lỗi khi nó xuất hiện.
            child: Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(LucideIcons.triangleAlert, size: 16, color: AppColors.error),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(widget.error!, style: AppText.bodySm.copyWith(color: AppColors.error)),
                  ),
                ],
              ),
            ),
          )
        else if (widget.maxLength != null)
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (_, value, _) => _helper('${value.text.characters.length}/${widget.maxLength} ký tự'),
          )
        else if (widget.helper != null)
          _helper(widget.helper!),
      ],
    );
  }

  Widget _helper(String text) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(text, style: AppText.caption.copyWith(color: AppColors.muted)),
  );
}

/// Nhãn phía trên ô: 14/500 ink-2; ô bắt buộc có dấu * màu error.
Widget fieldLabel(String text, {bool required = false}) => Text.rich(
  TextSpan(
    text: text,
    children: [
      if (required)
        TextSpan(
          text: ' *',
          style: AppText.fieldLabel.copyWith(color: AppColors.error),
        ),
    ],
  ),
  style: AppText.fieldLabel.copyWith(color: AppColors.ink2),
);
