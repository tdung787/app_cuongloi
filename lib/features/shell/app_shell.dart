import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_header.dart';
import '../../core/widgets/app_tab_bar.dart';
import '../emergency/emergency_sheet.dart';
import '../warnings/data/warning_repository.dart';

/// Thứ tự tab từ trái sang phải; đường dẫn theo web để dùng cho deep link.
const appTabs = <({String label, IconData icon, String path})>[
  (label: 'Trang chủ', icon: LucideIcons.house, path: '/'),
  (label: 'Bản đồ', icon: LucideIcons.map, path: '/ban-do'),
  (label: 'Thời tiết', icon: LucideIcons.cloudSun, path: '/thoi-tiet'),
  (label: 'Tin', icon: LucideIcons.newspaper, path: '/tin-tuc'),
  (label: 'Thêm', icon: LucideIcons.layoutGrid, path: '/them'),
];

const _mapTab = 1;
const _newsTab = 3;

/// Khung chung của 5 tab: thanh tiêu đề, nội dung tab, thanh tab.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onMap = shell.currentIndex == _mapTab;
    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            compact: onMap,
            onEmergency: () => showEmergencySheet(context),
            // shortcut: nút tìm kiếm chưa làm gì, nối vào màn tìm kiếm bản đồ ở giai đoạn 7.
            onSearch: onMap ? () {} : null,
            onMarkLongPress: kDebugMode ? () => context.push('/thanh-phan') : null,
          ),
          Expanded(child: shell),
        ],
      ),
      bottomNavigationBar: AppTabBar(
        tabs: [for (final t in appTabs) (label: t.label, icon: t.icon)],
        currentIndex: shell.currentIndex,
        dotIndex: ref.watch(newsTabDotProvider) ? _newsTab : null,
        // Chạm lại tab đang mở thì về màn đầu của tab đó.
        onTap: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}
