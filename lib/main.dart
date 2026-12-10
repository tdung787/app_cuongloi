import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

void main() {
  LucideIcons.forceCompileTimeTreeShaking(); // chỉ đóng gói các icon dùng tới
  WidgetsFlutterBinding.ensureInitialized();
  // Chỉ màn dọc; xem ảnh/video toàn màn hình sẽ mở xoay ngang riêng.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const App());
}
