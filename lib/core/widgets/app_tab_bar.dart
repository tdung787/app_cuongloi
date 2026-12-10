import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'pressable.dart';

typedef AppTab = ({String label, IconData icon});

/// Thanh tab đáy: nền trắng, viền trên line, icon 24, nhãn 12/500 một dòng.
/// Đang chọn: icon và chữ primary, viên thuốc cham-50 sau icon. Chưa chọn: muted.
/// [dotIndex]: tab hiện chấm đỏ (tab Tin khi có bản tin cấp 2 trở lên).
class AppTabBar extends StatelessWidget {
  const AppTabBar({super.key, required this.tabs, required this.currentIndex, required this.onTap, this.dotIndex});

  final List<AppTab> tabs;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int? dotIndex;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    // Thanh 3 nút (đệm ≥ 40): 64 + đệm. Điều hướng cử chỉ: 64 gồm cả đệm, nhưng phần nội dung
    // không dưới 52 (khi đó 52 + đệm).
    final contentHeight = inset >= AppSize.threeButtonInset
        ? AppSize.tabBar
        : math.max(AppSize.tabBarContentMin, AppSize.tabBar - inset);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.base100,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      padding: EdgeInsets.only(bottom: inset),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: contentHeight - 1), // viền trên 1 nằm trong chiều cao
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: _TabItem(tab: tabs[i], selected: i == currentIndex, dot: i == dotIndex, onTap: () => onTap(i)),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.tab, required this.selected, required this.dot, required this.onTap});

  final AppTab tab;
  final bool selected;
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.muted;
    // Nhấn giữ hiện nhãn cỡ lớn (nhãn tab bị giới hạn 1,3 lần). Tooltip không đọc lại nhãn.
    return Tooltip(
      message: tab.label,
      triggerMode: TooltipTriggerMode.longPress,
      excludeFromSemantics: true,
      child: Pressable(
        onPressed: onTap,
        selected: selected,
        semanticLabel: dot ? '${tab.label}, có cảnh báo mới' : tab.label,
        radius: AppRadius.card,
        builder: (context, pressed) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 32,
              decoration: BoxDecoration(
                color: selected || pressed ? AppColors.cham50 : null,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Icon(tab.icon, size: AppSize.iconInBox, color: color),
                  if (dot)
                    Positioned(
                      top: 3,
                      right: 13,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: CapLevel.c3.solid,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.base100, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            // Giới hạn 1,3 lần, rồi thu nhỏ nếu vẫn không vừa ô: luôn hiện đủ chữ, không cắt bằng "…".
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: AppSize.barTextScaleMax,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(tab.label, maxLines: 1, softWrap: false, style: AppText.tab.copyWith(color: color)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
