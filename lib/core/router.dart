import 'package:go_router/go_router.dart';

import '../features/components/thanh_phan_page.dart';
import '../features/shell/app_shell.dart';
import '../features/shell/tab_placeholder.dart';

/// Giai đoạn làm màn thật của từng tab, theo docs/thu-tu-lam.md.
const _stages = [3, 7, 3, 4, 6];

GoRouter buildRouter() => GoRouter(
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        for (var i = 0; i < appTabs.length; i++)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: appTabs[i].path,
                builder: (_, _) => TabPlaceholder(title: appTabs[i].label, stage: _stages[i]),
              ),
            ],
          ),
      ],
    ),
    // Trang ẩn để so với ảnh docs/design/1-he-thong-thiet-ke.
    GoRoute(path: '/thanh-phan', builder: (_, _) => const ThanhPhanPage()),
  ],
);
