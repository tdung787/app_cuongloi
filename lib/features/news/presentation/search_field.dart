import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/pressable.dart';

/// Ô tìm cao 44: icon kính lúp, chữ gợi ý, nút xoá khi đã gõ.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    widget.controller.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
      borderSide: const BorderSide(color: AppColors.line),
    );
    return TextField(
      controller: widget.controller,
      focusNode: _focus,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textInputAction: TextInputAction.search,
      style: AppText.body.copyWith(color: AppColors.ink),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: AppColors.base100,
        hintText: widget.hint,
        hintStyle: AppText.body.copyWith(color: AppColors.muted),
        constraints: const BoxConstraints(minHeight: AppSize.control),
        contentPadding: const EdgeInsets.symmetric(vertical: AppSpace.gap + 2),
        prefixIconConstraints: const BoxConstraints.tightFor(width: AppSize.control, height: AppSize.control),
        suffixIconConstraints: const BoxConstraints.tightFor(width: AppSize.control, height: AppSize.control),
        prefixIcon: const Icon(LucideIcons.search, size: AppSize.iconInButton, color: AppColors.ink2),
        suffixIcon: widget.controller.text.isEmpty
            ? null
            : Pressable(
                semanticLabel: 'Xoá chữ tìm',
                onPressed: () {
                  widget.controller.clear();
                  widget.onClear();
                },
                builder: (context, _) => const Icon(LucideIcons.x, size: AppSize.iconInButton, color: AppColors.ink2),
              ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.primary, width: 2)),
      ),
    );
  }
}
