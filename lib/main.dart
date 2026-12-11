import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'core/data/providers.dart';
import 'core/data/user_store.dart';
import 'features/onboarding/presentation/onboarding_page.dart';

Future<void> main() async {
  LucideIcons.forceCompileTimeTreeShaking(); // chỉ đóng gói các icon dùng tới
  WidgetsFlutterBinding.ensureInitialized();
  // Chỉ màn dọc; xem ảnh/video toàn màn hình sẽ mở xoay ngang riêng.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Phông nhúng dạng asset không tự có trong trang giấy phép như các gói Dart.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Be Vietnam Pro'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final dir = await getApplicationSupportDirectory();
  // Đọc một tệp nhỏ trên máy, không chờ mạng: biết có mở màn chọn thôn hay không trước khi dựng app.
  final firstRun = await isFirstRun(UserStore(Directory('${dir.path}/user')));
  runApp(
    ProviderScope(
      overrides: [appDirProvider.overrideWithValue(dir), firstRunProvider.overrideWithValue(firstRun)],
      // Không tự thử lại khi lỗi: 429 đã đợi trong HttpJsonApi, còn lại người dùng bấm "Thử lại" hoặc kéo để tải lại.
      retry: (_, _) => null,
      child: const App(),
    ),
  );
}
