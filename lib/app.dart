import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/data/providers.dart';
import 'core/router.dart';
import 'core/theme/app_theme.dart';
import 'features/catalog/data/catalog_repository.dart';
import 'features/home/data/home_repository.dart';
import 'features/map/data/map_repository.dart';
import 'features/news/data/news_repository.dart';
import 'features/warnings/data/warning_repository.dart';
import 'features/weather/data/weather_repository.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  final GoRouter _router = buildRouter();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Chưa có thông báo đẩy: tải dữ liệu mới khi mở app và khi quay lại app.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _prefetch();
  }

  /// Lưu sẵn những thứ cần khi mất mạng: bản tin cảnh báo, danh mục (số điện thoại), lớp bản đồ.
  /// Riverpod 3 tạm dừng provider không ai nghe, nên phải giữ một người nghe tới khi đóng app.
  void _prefetch() {
    ref.listenManual(warningsProvider, (_, _) {});
    ref.listenManual(catalogProvider, (_, _) {});
    syncOfflineLayers(ref.read(cachedLoaderProvider));
  }

  void _refresh() {
    // Chỉ gọi mạng khi bản đã lưu hết hạn (xem CachePolicy).
    for (final p in [warningsProvider, homeProvider, catalogProvider]) {
      ref.invalidate(p);
    }
    ref.invalidate(newsFirstPageProvider);
    ref.invalidate(weatherProvider);
    ref.invalidate(pointsNowProvider);
    syncOfflineLayers(ref.read(cachedLoaderProvider));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'PCTT Cường Lợi',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      themeMode: ThemeMode.light,
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      // material_ui đã gồm GlobalWidgetsLocalizations và GlobalCupertinoLocalizations; khỏi thêm flutter_localizations.
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: _router,
    );
  }
}
