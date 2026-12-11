import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

const demoBannerText = 'Bản thử - dữ liệu giả';

/// Dải vàng trên đầu mọi màn của bản thử nghiệm (build kèm DU_LIEU_GIA=true).
/// Vùng thanh trạng thái giữ nền cham-900 như thanh tiêu đề; màn bên dưới không còn lề trên.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.viewPaddingOf(context).top;
    return Column(
      children: [
        AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Container(height: top, color: AppColors.cham900),
        ),
        Material(
          color: CapLevel.c1.solid, // vàng của cấp "Theo dõi"; chữ ink đạt 4,5:1 (CapLevel.onSolid)
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen, vertical: AppSpace.xs),
            child: Text(
              demoBannerText,
              textAlign: TextAlign.center,
              style: AppText.tag.copyWith(color: CapLevel.c1.onSolid),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: true, child: child),
        ),
      ],
    );
  }
}
