import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../data/map_prefs.dart';
import '../domain/forecast.dart';
import '../domain/map_point.dart';
import 'map_sheets.dart';
import 'map_symbols.dart';

/// Chú giải (mục 11, ảnh 04): mỗi lớp đang bật là một nhóm.
class LegendSheet extends StatelessWidget {
  const LegendSheet({super.key, required this.layer, required this.prefs, required this.showsUser});

  /// Lớp lưới đang xem (null khi chưa bật hoặc mất mạng).
  final ForecastLayer? layer;
  final MapPrefs prefs;
  final bool showsUser;

  @override
  Widget build(BuildContext context) {
    final l = layer;
    final points = prefs.shows(FeatureLayer.landslides) || prefs.shows(FeatureLayer.floods);
    return ConstrainedBox(
      // Nửa màn hình, cuộn khi dài hoặc chữ to.
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.62),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.screen, AppSpace.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHeader('Chú giải'),
              if (l != null) ...[SheetGroupTitle('${layerName(l)} - ${l.label} (${l.unit})'), _Scale(l)],
              if (points) ...[
                const SheetGroupTitle('Mức nguy cơ của điểm (theo khảo sát)'),
                _Grid([
                  for (final level in Pending.pointRisk.keys)
                    _Item(PointSymbol(kind: PointKind.landslide, level: level), level),
                  if (prefs.shows(FeatureLayer.floods))
                    const _Item(PointSymbol(kind: PointKind.flood, level: 'Trung bình'), 'Điểm ngập (tam giác)'),
                ]),
              ],
              const SheetGroupTitle('Đường và vùng'),
              _Grid([
                const _Item(_Line(AppColors.mapCommuneBorder, 2, 6, 3), 'Ranh giới xã'),
                if (prefs.shows(FeatureLayer.hamlets))
                  const _Item(_Line(AppColors.mapHamlet, 1, 2, 2), 'Ranh giới thôn'),
                if (prefs.shows(FeatureLayer.shelters)) const _Item(PointSymbol(kind: PointKind.shelter), 'Khu sơ tán'),
                if (showsUser) const _Item(_UserDot(), 'Vị trí của bạn'),
              ]),
              // Vòng nguy hiểm (mục 19), hàng riêng vì nhãn dài; con số và các mức lấy từ Pending.
              if (points) ...[
                const SizedBox(height: AppSpace.gap),
                _Item(
                  const _Zone(),
                  'Vòng ${Pending.dangerRadius.round()} m quanh điểm nguy cơ ${Pending.dangerLevels.join(', ')}',
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Dải màu theo các mức của lớp lưới, nhãn dưới mỗi ô.
class _Scale extends StatelessWidget {
  const _Scale(this.layer);
  final ForecastLayer layer;

  @override
  Widget build(BuildContext context) {
    final big = MediaQuery.textScalerOf(context).scale(14) / 14 > AppSize.barTextScaleMax;
    return LayoutBuilder(
      builder: (context, c) {
        final n = layer.levels.length;
        final cols = big ? 2 : (n < 4 ? n : 4);
        final w = (c.maxWidth - AppSpace.gap * (cols - 1)) / cols;
        return Wrap(
          spacing: AppSpace.gap,
          runSpacing: AppSpace.gap,
          children: [
            for (final level in layer.levels)
              SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: AppSize.chipIcon,
                      decoration: BoxDecoration(
                        color: level.color.withValues(alpha: AppColors.mapGridOpacity),
                        border: Border.all(color: Color.lerp(level.color, AppColors.ink, 0.25)!),
                        borderRadius: BorderRadius.circular(AppSpace.xs),
                      ),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(level.label, style: AppText.caption.copyWith(color: AppColors.ink2)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Hai cột mục chú giải; chữ to thì một cột.
class _Grid extends StatelessWidget {
  const _Grid(this.items);
  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    final big = MediaQuery.textScalerOf(context).scale(16) / 16 > AppSize.barTextScaleMax;
    return LayoutBuilder(
      builder: (context, c) => Wrap(
        runSpacing: AppSpace.gap,
        children: [for (final i in items) SizedBox(width: big ? c.maxWidth : c.maxWidth / 2, child: i)],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.symbol, this.label);
  final Widget symbol;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: AppSize.mapPin + 4,
        child: Center(child: symbol),
      ),
      const SizedBox(width: AppSpace.gap),
      Expanded(child: Text(label, style: AppText.body)),
    ],
  );
}

/// Mẫu nét: nét đứt dài (ranh giới xã) hay chấm (ranh giới thôn).
class _Line extends StatelessWidget {
  const _Line(this.color, this.width, this.on, this.off);

  final Color color;
  final double width;
  final double on;
  final double off;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(AppSize.mapPin, AppSize.mapPoint), painter: _LinePainter(this));
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.line);
  final _Line line;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    paintDashed(
      canvas,
      Path()
        ..moveTo(0, y)
        ..lineTo(size.width, y),
      line.color,
      line.width,
      line.on,
      line.off,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) => false;
}

class _UserDot extends StatelessWidget {
  const _UserDot();

  @override
  Widget build(BuildContext context) => Container(
    width: AppSize.mapUserDot * 2 + 4,
    height: AppSize.mapUserDot * 2 + 4,
    decoration: BoxDecoration(
      color: AppColors.mapUser,
      shape: BoxShape.circle,
      border: Border.all(color: AppColors.base100, width: 2),
    ),
  );
}

/// Mẫu vòng nguy hiểm: nét đứt màu mức Cao, nền cùng màu mờ, như trên bản đồ.
class _Zone extends StatelessWidget {
  const _Zone();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size.square(AppSize.mapPin), painter: const _ZonePainter());
}

class _ZonePainter extends CustomPainter {
  const _ZonePainter();

  @override
  void paint(Canvas canvas, Size size) =>
      paintDangerZone(canvas, size.center(Offset.zero), size.shortestSide / 2 - 1, Pending.dangerLevels.first);

  @override
  bool shouldRepaint(_ZonePainter old) => false;
}
