import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Thẻ: nền trắng, viền line 1px, bo 16, không đổ bóng. Có [header] thì đầu thẻ nằm trên cùng.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.header, this.padding = const EdgeInsets.all(AppSpace.card)});

  final Widget child;
  final CardHeader? header;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.base100,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Đầu thẻ: vạch màu 3px, ô icon 32 tô màu, tiêu đề 17/600, nền chuyển từ cham-100 sang trắng.
/// Truyền [cap] thì vạch, ô icon và nền nhạt theo màu cấp.
class CardHeader extends StatelessWidget {
  const CardHeader({super.key, required this.icon, required this.title, this.subtitle, this.cap, this.trailing});

  final IconData icon;
  final String title;

  /// Dòng dưới tiêu đề, ví dụ "Cập nhật 15:00".
  final String? subtitle;
  final CapLevel? cap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final solid = cap?.solid ?? AppColors.primary;
    final onSolid = cap?.onSolid ?? AppColors.base100;
    final tint = cap?.soft ?? AppColors.cham100;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint, AppColors.base100],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: solid,
            child: const SizedBox(height: AppSize.cardBar),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.card, 12, AppSpace.card, 0),
            child: Row(
              children: [
                Container(
                  width: AppSize.iconBox,
                  height: AppSize.iconBox,
                  decoration: BoxDecoration(color: solid, borderRadius: BorderRadius.circular(AppRadius.badge)),
                  child: Icon(icon, size: AppSize.icon, color: onSolid),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(header: true, child: Text(title, style: AppText.cardTitle)),
                      if (subtitle != null) Text(subtitle!, style: AppText.caption.copyWith(color: AppColors.muted)),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
