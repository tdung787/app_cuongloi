import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Mở bảng trượt đáy: nền trắng, bo trên 16, tay kéo 36 × 4, bóng lớn (xem bottomSheetTheme).
/// Bảng cao vừa nội dung và cuộn được khi chữ to.
/// Bảng kéo được từ nửa lên toàn màn hình: xem showPointSheet (màn Bản đồ).
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.screen, AppSpace.screen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(title, style: AppText.h2)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
            ],
            const SizedBox(height: 12),
            builder(context),
          ],
        ),
      ),
    ),
  );
}
