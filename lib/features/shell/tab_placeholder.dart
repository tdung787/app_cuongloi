import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/state_views.dart';

/// Trang giữ chỗ cho tab chưa làm. Mỗi tab có màn thật ở giai đoạn ghi trong [stage].
class TabPlaceholder extends StatelessWidget {
  const TabPlaceholder({super.key, required this.title, required this.stage});

  final String title;
  final int stage;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpace.screen),
      children: [
        Semantics(header: true, child: Text(title, style: AppText.h1)),
        const SizedBox(height: AppSpace.cardGap),
        EmptyState('Màn này làm ở giai đoạn $stage.'),
      ],
    );
  }
}
