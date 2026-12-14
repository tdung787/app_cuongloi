import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../domain/forecast.dart';
import '../domain/map_index.dart';
import '../domain/map_point.dart';
import 'map_sheets.dart';
import 'map_symbols.dart';

/// Tên hình ghim trong chú giải.
const _shapeNames = {'circle': 'tròn', 'triangle': 'tam giác', 'diamond': 'hình thoi', 'square': 'vuông'};

/// Chú giải (mục 11, ảnh 04): mỗi lớp đang bật là một nhóm.
class LegendSheet extends StatelessWidget {
  const LegendSheet({
    super.key,
    required this.layer,
    required this.shown,
    required this.overlays,
    required this.showsUser,
    required this.floodAlert,
  });

  /// Lớp lưới đang xem (null khi chưa bật hoặc mất mạng).
  final ForecastLayer? layer;

  /// Khoá các lớp geojson đang hiện.
  final Set<String> shown;

  /// Lớp đang hiện vẽ theo kiểu máy chủ (dân cư, lớp mới).
  final List<MapLayer> overlays;
  final bool showsUser;

  /// Điểm ngập đang có vòng nguy hiểm (bản tin ngập cấp 3 ở thôn của máy).
  final bool floodAlert;

  @override
  Widget build(BuildContext context) {
    final l = layer;
    final pointKinds = [
      for (final k in PointKind.values)
        if (k != PointKind.shelter && shown.contains(k.layer)) k,
    ];
    // Điểm ngập vẽ một màu, không có mức nguy cơ.
    final leveled = pointKinds.where((k) => k != PointKind.flood).toList();
    final points = leveled.isNotEmpty;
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
                    _Item(PointSymbol(kind: leveled.first, level: level), level),
                ]),
              ],
              if (pointKinds.isNotEmpty) ...[
                const SheetGroupTitle('Loại điểm'),
                _Grid([
                  for (final k in pointKinds)
                    _Item(
                      PointSymbol(kind: k, level: 'Trung bình'),
                      '${k.label} (${_shapeNames[pointShapeOf(k.layer)] ?? pointShapeOf(k.layer)})',
                    ),
                ]),
              ],
              const SheetGroupTitle('Đường và vùng'),
              _Grid([
                if (shown.contains('ranh-gioi'))
                  const _Item(_Line(AppColors.mapCommuneBorder, 2, 6, 3), 'Ranh giới xã'),
                if (shown.contains('xom')) const _Item(_Line(AppColors.mapHamlet, 1, 2, 2), 'Ranh giới thôn'),
                if (shown.contains('khu-so-tan')) const _Item(PointSymbol(kind: PointKind.shelter), 'Khu sơ tán'),
                if (showsUser) const _Item(_UserDot(), 'Vị trí của bạn'),
              ]),
              // Vòng nguy hiểm (mục 19), hàng riêng vì nhãn dài; con số và các mức lấy từ Pending.
              if (points) ...[
                const SizedBox(height: AppSpace.gap),
                _Item(
                  _Zone(Pending.pointRisk[Pending.dangerLevels.first]!.color),
                  'Vòng ${Pending.dangerRadius.round()} m quanh điểm nguy cơ ${Pending.dangerLevels.join(', ')}'
                  ' (hiện khi phóng gần)',
                ),
              ],
              if (floodAlert && shown.contains(PointKind.flood.layer)) ...[
                const SizedBox(height: AppSpace.gap),
                _Item(
                  const _Zone(Pending.floodPointColor),
                  'Vòng ${Pending.floodDangerRadius.round()} m quanh điểm ngập, khi có bản tin ngập cấp 3',
                ),
              ],
              // Lớp vẽ theo kiểu máy chủ: mỗi nhóm màu một mục; một màu thì một mục mang tên lớp.
              for (final o in overlays) ...[
                SheetGroupTitle(o.label),
                _Grid([
                  if (o.style.classes.isEmpty)
                    _Item(_Swatch(o.style.geometry, o.style.colorOf(null), o.style.shape), o.label)
                  else
                    for (final c in o.style.classes) _Item(_Swatch(o.style.geometry, c.color, o.style.shape), c.label),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Mẫu của lớp vẽ theo kiểu máy chủ: chấm, ghim, đường hoặc ô vùng.
class _Swatch extends StatelessWidget {
  const _Swatch(this.geometry, this.color, this.shape);

  final String geometry;
  final Color color;
  final String? shape;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(AppSize.mapPin, AppSize.mapPoint), painter: _SwatchPainter(this));
}

class _SwatchPainter extends CustomPainter {
  const _SwatchPainter(this.s);
  final _Swatch s;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    switch (s.geometry) {
      case 'dot':
        canvas.drawCircle(at, AppSize.mapDot + 1, Paint()..color = s.color);
      case 'point':
        paintShape(canvas, at, AppSize.mapPoint - 4, s.shape ?? 'circle', s.color);
      case 'line':
        canvas.drawLine(
          Offset(0, at.dy),
          Offset(size.width, at.dy),
          Paint()
            ..color = s.color
            ..strokeWidth = 2,
        );
      default:
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: at, width: size.width, height: size.height),
          const Radius.circular(3),
        );
        canvas
          ..drawRRect(r, Paint()..color = s.color.withValues(alpha: 0.6))
          ..drawRRect(
            r,
            Paint()
              ..color = s.color
              ..style = PaintingStyle.stroke,
          );
    }
  }

  @override
  bool shouldRepaint(_SwatchPainter old) => old.s.color != s.color || old.s.geometry != s.geometry;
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

/// Mẫu vòng nguy hiểm: nét đứt, nền cùng màu mờ, như trên bản đồ.
class _Zone extends StatelessWidget {
  const _Zone(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size.square(AppSize.mapPin), painter: _ZonePainter(color));
}

class _ZonePainter extends CustomPainter {
  const _ZonePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintDangerZone(canvas, size.center(Offset.zero), size.shortestSide / 2 - 1, color);

  @override
  bool shouldRepaint(_ZonePainter old) => old.color != color;
}
