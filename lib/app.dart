import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/data/providers.dart';
import 'core/location/location_service.dart';
import 'core/router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_snackbar.dart';
import 'core/widgets/demo_banner.dart';
import 'features/catalog/data/catalog_repository.dart';
import 'features/danger/presentation/danger_alerts.dart';
import 'features/home/data/home_repository.dart';
import 'features/map/data/forecast_repository.dart';
import 'features/map/data/map_repository.dart';
import 'features/news/data/news_repository.dart';
import 'features/onboarding/presentation/onboarding_page.dart';
import 'features/reports/data/report_photos.dart';
import 'features/reports/data/report_repository.dart';
import 'features/warnings/data/warning_repository.dart';
import 'features/weather/data/weather_repository.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  late final GoRouter _router = buildRouter(firstRun: ref.read(firstRunProvider));
  late final AppLifecycleListener _lifecycle;
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    // Chưa có thông báo đẩy: tải dữ liệu mới khi mở app và khi quay lại app.
    // Vị trí chỉ theo dõi khi app đang hiện (cảnh báo vùng nguy hiểm, mục 19): chạy nền thì dừng.
    _lifecycle = AppLifecycleListener(
      onResume: _refresh,
      onHide: () => ref.read(userLocationProvider.notifier).pauseWatch(),
      onShow: () => ref.read(userLocationProvider.notifier).resumeWatch(),
    );
    _prefetch();
    // Sau khung hình đầu: dọn ảnh tạm của phản ánh còn sót, không làm chậm lúc mở app.
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(reportPhotosProvider).sweepTemp().catchError((_) {}));
  }

  /// Lưu sẵn những thứ cần khi mất mạng: bản tin cảnh báo, danh mục (số điện thoại), lớp bản đồ.
  /// Riverpod 3 tạm dừng provider không ai nghe, nên phải giữ một người nghe tới khi đóng app.
  void _prefetch() {
    ref.listenManual(warningsProvider, (_, _) {});
    ref.listenManual(catalogProvider, (_, _) {});
    // Hàng chờ phản ánh: mở app là gửi tiếp những phản ánh còn chờ.
    ref.listenManual(reportsProvider, (_, _) {});
    ref.listenManual(autoSentProvider, (_, code) {
      if (code != null) _messenger.currentState?.showSnackBar(appSnackBar('Đã gửi phản ánh, mã $code.'));
    });
    syncOfflineLayers(ref.read(cachedLoaderProvider));
    listenDangerAlerts(ref, _router);
  }

  void _refresh() {
    // Chỉ gọi mạng khi bản đã lưu hết hạn (xem CachePolicy).
    for (final p in [warningsProvider, homeProvider, catalogProvider, mapIndexProvider, forecastIndexProvider]) {
      ref.invalidate(p);
    }
    ref.invalidate(newsFirstPageProvider);
    ref.invalidate(weatherProvider);
    ref.invalidate(pointsNowProvider);
    ref.read(reportsProvider.notifier).sendPending();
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
      scaffoldMessengerKey: _messenger,
      builder: ref.watch(demoBuildProvider) ? (context, child) => DemoBanner(child: child!) : null,
    );
  }
}
