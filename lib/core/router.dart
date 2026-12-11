import 'package:go_router/go_router.dart';

import 'package:material_ui/material_ui.dart';

import '../features/about/about_page.dart';
import '../features/assistant/presentation/assistant_page.dart';
import '../features/components/thanh_phan_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/media/presentation/album_page.dart';
import '../features/media/presentation/media_page.dart';
import '../features/more/more_page.dart';
import '../features/more/notification_settings_page.dart';
import '../features/news/presentation/article_page.dart';
import '../features/news/presentation/guide_page.dart';
import '../features/news/presentation/news_list_page.dart';
import '../features/onboarding/presentation/hamlet_chooser.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/permissions/permission_page.dart';
import '../features/reports/presentation/my_reports_page.dart';
import '../features/reports/presentation/report_detail_page.dart';
import '../features/reports/presentation/report_form_page.dart';
import '../features/reports/presentation/report_result_page.dart';
import '../features/shell/app_shell.dart';
import '../features/shell/tab_placeholder.dart';
import '../features/warnings/presentation/warning_detail_page.dart';
import '../features/weather/presentation/weather_page.dart';

/// Màn của từng tab; màn chưa làm ghi giai đoạn theo docs/thu-tu-lam.md.
Widget _tabPage(int i) => switch (i) {
  0 => const HomePage(),
  2 => const WeatherPage(),
  3 => const NewsListPage(),
  4 => const MorePage(),
  _ => TabPlaceholder(title: appTabs[i].label, stage: const [3, 7, 3, 4, 6][i]),
};

/// Màn con trong từng tab (thanh tab vẫn hiện, tab cha vẫn sáng).
List<RouteBase> _subRoutes(int i) => switch (i) {
  3 => [
    GoRoute(
      path: 'canh-bao/:id',
      builder: (_, s) => WarningDetailPage(id: int.tryParse(s.pathParameters['id']!) ?? -1),
    ),
    GoRoute(
      path: ':slug',
      builder: (_, s) =>
          ArticlePage(slug: s.pathParameters['slug']!, backLabel: 'Tin và cảnh báo', backPath: '/tin-tuc'),
    ),
  ],
  4 => [
    GoRoute(
      path: 'cam-nang',
      builder: (_, _) => const GuidePage(),
      routes: [
        GoRoute(
          path: ':slug',
          builder: (_, s) =>
              ArticlePage(slug: s.pathParameters['slug']!, backLabel: 'Cẩm nang ứng phó', backPath: '/them/cam-nang'),
        ),
      ],
    ),
    GoRoute(path: 'thon', builder: (_, _) => const HamletPage()),
    GoRoute(path: 'tro-ly', builder: (_, _) => const AssistantPage()),
    GoRoute(path: 'gioi-thieu', builder: (_, _) => const AboutPage()),
    GoRoute(path: 'cai-dat-thong-bao', builder: (_, _) => const NotificationSettingsPage()),
    GoRoute(
      path: 'anh-video',
      builder: (_, s) => MediaPage(videos: s.uri.queryParameters['tab'] == 'video'),
      routes: [
        GoRoute(
          path: ':slug',
          builder: (_, s) => AlbumPage(slug: s.pathParameters['slug']!),
        ),
      ],
    ),
    GoRoute(path: 'phan-anh', builder: (_, _) => const ReportFormPage()),
    // Màn kết quả là anh em của form, không phải con: bấm quay lại thì về Thêm, không về form đã gửi.
    GoRoute(
      path: 'phan-anh-xong',
      builder: (_, s) => ReportResultPage.sent(code: s.uri.queryParameters['ma'] ?? ''),
    ),
    GoRoute(
      path: 'phan-anh-da-luu',
      builder: (_, s) => ReportResultPage.saved(
        savedAt: DateTime.tryParse(s.uri.queryParameters['luc'] ?? '') ?? DateTime.now(),
        photos: int.tryParse(s.uri.queryParameters['anh'] ?? '') ?? 0,
      ),
    ),
    GoRoute(
      path: 'phan-anh-cua-toi',
      builder: (_, _) => const MyReportsPage(),
      routes: [
        GoRoute(
          path: ':ma',
          builder: (_, s) => ReportDetailPage(code: s.pathParameters['ma']!.toUpperCase()),
        ),
      ],
    ),
  ],
  _ => const [],
};

/// [firstRun]: máy chưa qua lần mở đầu, mở thẳng màn chọn thôn.
GoRouter buildRouter({bool firstRun = false}) => GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: firstRun ? '/bat-dau' : '/',
  routes: [
    GoRoute(path: '/bat-dau', builder: (_, _) => const OnboardingPage()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        for (var i = 0; i < appTabs.length; i++)
          StatefulShellBranch(
            routes: [GoRoute(path: appTabs[i].path, builder: (_, _) => _tabPage(i), routes: _subRoutes(i))],
          ),
      ],
    ),
    // Trang ẩn để so với ảnh docs/design/1-he-thong-thiet-ke.
    GoRoute(path: '/thanh-phan', builder: (_, _) => const ThanhPhanPage()),
  ],
);
