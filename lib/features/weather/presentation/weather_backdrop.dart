import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../domain/weather_text.dart';

/// Đầu thẻ thời tiết: ảnh nền theo tình trạng, lớp phủ tối để chữ trắng đạt tương phản 4,5:1.
class WeatherBackdrop extends StatelessWidget {
  const WeatherBackdrop({super.key, required this.code, required this.child});

  final int? code;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.cham900, // khi ảnh chưa giải mã xong
        image: DecorationImage(
          image: AssetImage(backdropAsset(code)),
          fit: BoxFit.cover,
          colorFilter: const ColorFilter.mode(AppColors.photoScrim, BlendMode.srcOver),
        ),
      ),
      child: Padding(padding: const EdgeInsets.all(AppSpace.card), child: child),
    );
  }
}
