import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../danger/domain/danger.dart';
import '../data/map_prefs.dart';
import '../domain/map_point.dart';
import 'map_canvas.dart';
import 'map_symbols.dart';

/// Bản đồ vẽ tay trên nền trống từ các lớp đã lưu: dùng khi máy không có khoá Google Maps và trong test
/// (Google Maps không chạy trong test). Kéo để di chuyển, chụm ngón để phóng, chạm vào điểm để mở chi tiết.
class PaintedMapCanvas extends StatefulWidget {
  const PaintedMapCanvas({super.key, required this.args});

  final MapCanvasArgs args;

  @override
  State<PaintedMapCanvas> createState() => PaintedMapCanvasState();
}

class PaintedMapCanvasState extends State<PaintedMapCanvas> implements MapCanvasController {
  MapCamera? _camera;
  Size _size = Size.zero;
  double _startZoom = 0;

  /// Bán kính chạm quanh một điểm (vùng chạm 44).
  static const _hit = AppSize.touch / 2;

  MapScene get _scene => widget.args.scene;
  EdgeInsets get _pad => widget.args.padding;

  @override
  void initState() {
    super.initState();
    _camera = widget.args.initialCamera;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.args.onCreated(this);
    });
  }

  /// Điểm ảnh trên bản đồ của [p] (để test chạm đúng vào một điểm).
  Offset offsetOf(LatLon p) => _project(p.lon, p.lat);

  double get _pxPerDegree => 256 * math.pow(2, _camera!.zoom) / 360;

  Offset get _middle =>
      Offset(_pad.left + (_size.width - _pad.horizontal) / 2, _pad.top + (_size.height - _pad.vertical) / 2);

  Offset _project(double lon, double lat) {
    final c = _camera!, s = _pxPerDegree;
    final k = math.cos(c.lat * math.pi / 180); // vĩ độ giãn theo phép chiếu Mercator
    return _middle + Offset((lon - c.lon) * s, -(lat - c.lat) * s / k);
  }

  MapCamera _fit() {
    final e = _scene.extent;
    final lat = (e.south + e.north) / 2;
    final k = math.cos(lat * math.pi / 180);
    final w = math.max(1.0, _size.width - _pad.horizontal - 32), h = math.max(1.0, _size.height - _pad.vertical - 32);
    final zx = math.log(w / ((e.east - e.west) * 256 / 360)) / math.ln2;
    final zy = math.log(h / ((e.north - e.south) / k * 256 / 360)) / math.ln2;
    return (lat: lat, lon: (e.west + e.east) / 2, zoom: math.min(zx, zy));
  }

  @override
  Future<void> showExtent() async => setState(() => _camera = _fit());

  @override
  Future<void> moveTo(LatLon p, [double? zoom]) async =>
      setState(() => _camera = (lat: p.lat, lon: p.lon, zoom: zoom ?? _camera!.zoom));

  void _onTap(Offset at) {
    MapPoint? best;
    var bestD = _hit;
    for (final p in _scene.points) {
      final d = (_project(p.lon, p.lat) - at).distance;
      if (d <= bestD) (best, bestD) = (p, d);
    }
    best != null ? widget.args.onTapPoint(best) : widget.args.onTapMap();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        _camera ??= _fit();
        return GestureDetector(
          onTapUp: (d) => _onTap(d.localPosition),
          onScaleStart: (_) => _startZoom = _camera!.zoom,
          onScaleUpdate: (d) {
            final c = _camera!, s = _pxPerDegree, k = math.cos(c.lat * math.pi / 180);
            setState(
              () => _camera = (
                lat: c.lat + d.focalPointDelta.dy * k / s,
                lon: c.lon - d.focalPointDelta.dx / s,
                zoom: (_startZoom + math.log(d.scale) / math.ln2).clamp(minZoom, maxZoom),
              ),
            );
          },
          onScaleEnd: (_) => widget.args.onCameraIdle(_camera!),
          child: CustomPaint(size: _size, painter: _ScenePainter(_scene, _project, _camera!)),
        );
      },
    );
  }
}

/// Mét trên một độ vĩ.
const _metersPerDegree = 111320.0;

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.scene, this.project, this.camera);

  final MapScene scene;
  final Offset Function(double lon, double lat) project;
  final MapCamera camera;

  Path _path(List<LatLon> ring) => Path()..addPolygon([for (final p in ring) project(p.lon, p.lat)], true);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(scene.offline ? AppColors.base200 : AppColors.mapLand, BlendMode.src);

    if (scene.grid case final g?) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = AppColors.base100.withValues(alpha: AppColors.mapGridOpacity),
      );
      paintGrid(canvas, g.grid, g.values, g.layer, project);
      canvas.restore();
    }
    for (final h in scene.hamlets) {
      for (final r in h.rings) {
        paintDashed(canvas, _path(r), AppColors.mapHamlet.withValues(alpha: 0.6), 1, 4, 4);
      }
    }
    for (final r in scene.border) {
      paintDashed(canvas, _path(r), AppColors.mapCommuneBorder, 2, 10, 6);
    }
    for (final h in scene.hamlets) {
      paintHamletLabel(canvas, h.label, project(h.center.lon, h.center.lat));
    }

    if (scene.dangerRadius > 0) {
      // Mét ra điểm ảnh theo vĩ độ (cùng phép chiếu với [project]).
      final r =
          (project(camera.lon, camera.lat + scene.dangerRadius / _metersPerDegree) - project(camera.lon, camera.lat))
              .distance;
      final zones = (Offset.zero & size).inflate(r);
      for (final p in scene.points) {
        final at = project(p.lon, p.lat);
        if (isDangerPoint(p) && zones.contains(at)) paintDangerZone(canvas, at, r, p.level!);
      }
    }

    final view = (Offset.zero & size).inflate(AppSize.mapPin);
    for (final p in scene.points) {
      final at = project(p.lon, p.lat);
      if (!view.contains(at)) continue;
      if (p.kind == PointKind.shelter) {
        paintShelter(canvas, at);
      } else {
        paintRiskPoint(canvas, at, AppSize.mapPoint, p.level!, triangle: p.kind == PointKind.flood);
      }
    }
    if (scene.selected case final s?) {
      final at = project(s.lon, s.lat);
      paintSelection(canvas, at, s.kind == PointKind.shelter ? AppSize.mapPin : AppSize.mapPoint);
      if (s.kind == PointKind.shelter) {
        paintShelter(canvas, at);
      } else {
        paintRiskPoint(canvas, at, AppSize.mapPoint, s.level!, triangle: s.kind == PointKind.flood);
      }
    }
    if (scene.user case final u?) paintUser(canvas, project(u.lon, u.lat), ring: scene.userLevel?.solid);
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene || old.camera != camera;
}
