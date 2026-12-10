import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'core/data/providers.dart';

Future<void> main() async {
  LucideIcons.forceCompileTimeTreeShaking(); // chỉ đóng gói các icon dùng tới
  WidgetsFlutterBinding.ensureInitialized();
  // Chỉ màn dọc; xem ảnh/video toàn màn hình sẽ mở xoay ngang riêng.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final dir = await getApplicationSupportDirectory();
  runApp(
    ProviderScope(
      overrides: [appDirProvider.overrideWithValue(dir)],
      // Không tự thử lại khi lỗi: 429 đã đợi trong HttpJsonApi, còn lại người dùng bấm "Thử lại" hoặc kéo để tải lại.
      retry: (_, _) => null,
      child: const App(),
    ),
  );
}
