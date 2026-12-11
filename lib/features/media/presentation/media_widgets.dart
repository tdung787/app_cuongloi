import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';

/// Ảnh mạng phủ kín ô, nền cham-50 kèm icon ảnh khi chưa tải xong hoặc lỗi (ảnh 33-35 vẽ đúng trạng thái này).
/// Giải mã theo cỡ ô để đỡ tốn RAM trên máy yếu.
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.dim = false, this.showIcon = true});

  final String? url;

  /// Đang nhấn: phủ một lớp mờ.
  final bool dim;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    final empty = ColoredBox(
      color: AppColors.cham50,
      child: showIcon
          ? const Center(
              child: Icon(LucideIcons.image, size: AppSize.iconInBox, color: AppColors.ink2),
            )
          : const SizedBox.expand(),
    );
    return LayoutBuilder(
      builder: (context, c) {
        final px = (c.maxWidth * MediaQuery.devicePixelRatioOf(context)).round();
        return Stack(
          fit: StackFit.expand,
          children: [
            if (url == null)
              empty
            else
              Image.network(
                url!,
                fit: BoxFit.cover,
                cacheWidth: px > 0 ? px : null,
                errorBuilder: (_, _, _) => empty,
                frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : empty,
              ),
            if (dim) const ColoredBox(color: AppColors.pressScrim),
          ],
        );
      },
    );
  }
}
