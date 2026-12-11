import 'package:material_ui/material_ui.dart';

/// Thông báo ngắn: nền cham-950, chữ trắng 14, tối đa 2 dòng, hiện 4 giây, một nút chữ la-300.
/// Màu, lề 16 và khoảng cách 8 phía trên thanh tab nằm ở snackBarTheme.
void showAppSnackBar(BuildContext context, String message, {String? actionLabel, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(appSnackBar(message, actionLabel: actionLabel, onAction: onAction));
}

/// Dùng khi không có context dưới Scaffold (ví dụ báo từ hàng chờ phản ánh qua scaffoldMessengerKey).
SnackBar appSnackBar(String message, {String? actionLabel, VoidCallback? onAction}) => SnackBar(
  content: Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
  duration: const Duration(seconds: 4),
  action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
);
