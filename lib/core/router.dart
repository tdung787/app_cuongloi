import 'package:go_router/go_router.dart';

import 'package:material_ui/material_ui.dart';

import '../features/components/thanh_phan_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/shell/app_shell.dart';
import '../features/shell/tab_placeholder.dart';
import '../features/weather/presentation/weather_page.dart';

/// Màn của từng tab; màn chưa làm ghi giai đoạn theo docs/thu-tu-lam.md.
Widget _tabPage(int i) => switch (i) {
  0 => const HomePage(),
  2 => const WeatherPage(),
  _ => TabPlaceholder(title: appTabs[i].label, stage: const [3, 7, 3, 4, 6][i]),
};

GoRouter buildRouter() => GoRouter(
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        for (var i = 0; i < appTabs.length; i++)
          StatefulShellBranch(
            routes: [GoRoute(path: appTabs[i].path, builder: (_, _) => _tabPage(i))],
          ),
      ],
    ),
    // Trang ẩn để so với ảnh docs/design/1-he-thong-thiet-ke.
    GoRoute(path: '/thanh-phan', builder: (_, _) => const ThanhPhanPage()),
  ],
);
