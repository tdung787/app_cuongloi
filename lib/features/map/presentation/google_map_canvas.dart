import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../danger/domain/danger.dart';
import '../data/map_prefs.dart';
import '../domain/map_point.dart';
import 'map_canvas.dart';
import 'map_symbols.dart';
import 'painted_map_canvas.dart';

/// Google Maps khi máy có khoá; thiếu khoá thì vẽ các lớp đã lưu trên nền trống (màn Bản đồ hiện dải báo thiếu khoá).
class GoogleMapCanvas extends ConsumerWidget {
  const GoogleMapCanvas({super.key, required this.args});

  final MapCanvasArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(mapsKeyProvider)) {
    AsyncData(value: true) => _GoogleMapView(args: args),
    AsyncData() || AsyncError() => PaintedMapCanvas(args: args),
    _ => const ColoredBox(color: AppColors.mapLand),
  };
}

class _GoogleMapView extends StatefulWidget {
  const _GoogleMapView({required this.args});

  final MapCanvasArgs args;

  @override
  State<_GoogleMapView> createState() => _GoogleMapViewState();
}

class _GoogleMapViewState extends State<_GoogleMapView> implements MapCanvasController {
  GoogleMapController? _map;
  String? _lightStyle;
  CameraPosition? _camera;

  /// Ảnh ghim dựng một lần cho mỗi kiểu (mức × hình × đang chọn), dùng lại cho mọi điểm cùng kiểu.
  final _icons = <String, BitmapDescriptor>{};
  double _dpr = 0;

  // Tập đối tượng chỉ dựng lại khi dữ liệu đổi, để cuộn và phóng không phải gửi lại 180 ghim qua kênh native.
  Set<Marker> _markers = const {};
  Set<Polyline> _lines = const {};
  Set<GroundOverlay> _overlays = const {};
  Set<Circle> _zones = const {};
  Set<Polyline> _zoneLines = const {};
  Object? _markersFor, _linesFor, _gridFor, _zonesFor;

  MapScene get _scene => widget.args.scene;

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/map/nen-nhat.json').then((s) {
      if (mounted) setState(() => _lightStyle = s);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    if (dpr != _dpr) {
      _dpr = dpr;
      _icons.clear();
      _markersFor = null;
      _buildIcons();
    }
  }

  @override
  void didUpdateWidget(_GoogleMapView old) {
    super.didUpdateWidget(old);
    _sync();
  }

  static String _riskKey(String level, bool triangle, bool selected) => 'r/$level/$triangle/$selected';
  static String _shelterKey(bool selected) => 's/$selected';
  static String _ringKey(CapLevel cap) => 'u/${cap.name}';

  static const _riskBox = Size.square(AppSize.mapPoint * 2);
  static const _shelterBox = Size.square(AppSize.mapPin * 1.8);
  static const _ringBox = Size.square((AppSize.mapUserDot + AppSize.mapUserRing + AppSize.mapUserRingWidth) * 2);

  Future<void> _buildIcons() async {
    final dpr = _dpr;
    Future<void> add(String key, Size box, void Function(Canvas c, Offset at) paint) async {
      final bytes = await renderPng(box, dpr, (c) => paint(c, box.center(Offset.zero)));
      _icons[key] = BytesMapBitmap(bytes, imagePixelRatio: dpr);
    }

    final jobs = <Future<void>>[];
    for (final level in Pending.pointRisk.keys) {
      for (final triangle in [false, true]) {
        for (final selected in [false, true]) {
          jobs.add(
            add(_riskKey(level, triangle, selected), _riskBox, (c, at) {
              if (selected) paintSelection(c, at, AppSize.mapPoint);
              paintRiskPoint(c, at, AppSize.mapPoint, level, triangle: triangle);
            }),
          );
        }
      }
    }
    for (final cap in CapLevel.values) {
      jobs.add(add(_ringKey(cap), _ringBox, (c, at) => paintUserRing(c, at, cap.solid)));
    }
    for (final selected in [false, true]) {
      jobs.add(
        add(_shelterKey(selected), _shelterBox, (c, at) {
          if (selected) paintSelection(c, at, AppSize.mapPin);
          paintShelter(c, at);
        }),
      );
    }
    await Future.wait(jobs);
    if (mounted && dpr == _dpr) setState(_sync);
  }

  Future<BitmapDescriptor> _labelIcon(String text) async {
    final key = 'l/$text';
    if (_icons[key] case final icon?) return icon;
    final tp = hamletLabel(text, halo: true);
    final box = Size(tp.width + 4, tp.height + 4);
    tp.dispose();
    final bytes = await renderPng(box, _dpr, (c) => paintHamletLabel(c, text, box.center(Offset.zero)));
    return _icons[key] = BytesMapBitmap(bytes, imagePixelRatio: _dpr);
  }

  /// So dữ liệu với lần dựng trước, chỉ dựng lại phần đổi.
  void _sync() {
    final s = _scene;
    final markersFor = (s.points, s.selected?.key, s.hamlets, _icons.length);
    if (markersFor != _markersFor && _icons.isNotEmpty) {
      _markersFor = markersFor;
      _markers = _buildMarkers(s);
      _addLabels(s, markersFor);
    }
    final linesFor = (s.border, s.hamlets);
    if (linesFor != _linesFor) {
      _linesFor = linesFor;
      _lines = _buildLines(s);
    }
    final zonesFor = (s.points, s.dangerRadius);
    if (zonesFor != _zonesFor) {
      _zonesFor = zonesFor;
      _buildZones(s);
    }
    final grid = s.grid;
    final gridFor = (grid?.values, grid?.layer.key);
    if (gridFor != _gridFor) {
      _gridFor = gridFor;
      if (grid == null) {
        _overlays = const {};
      } else {
        _renderGrid(grid, gridFor);
      }
    }
  }

  Set<Marker> _buildMarkers(MapScene s) {
    final out = <Marker>{};
    for (final p in s.points) {
      final selected = p.key == s.selected?.key;
      final shelter = p.kind == PointKind.shelter;
      final icon = _icons[shelter ? _shelterKey(selected) : _riskKey(p.level!, p.kind == PointKind.flood, selected)]!;
      out.add(
        Marker(
          markerId: MarkerId(p.key),
          position: LatLng(p.lat, p.lon),
          icon: icon,
          anchor: const Offset(0.5, 0.5),
          consumeTapEvents: true,
          // TalkBack đọc tiêu đề của ghim.
          infoWindow: InfoWindow(title: shelter ? p.title : '${p.title}, mức nguy cơ ${p.level}'),
          zIndexInt: selected ? 20 : (shelter ? 1 : 2 + Pending.pointRisk.keys.toList().indexOf(p.level!)),
          onTap: () => widget.args.onTapPoint(p),
        ),
      );
    }
    return out;
  }

  /// Vòng màu cấp quanh chấm xanh của Google khi đang trong vùng nguy hiểm. Tách khỏi [_markers] để mỗi lần
  /// vị trí đổi không phải dựng lại cả trăm ghim.
  Marker? _userRing(MapScene s) {
    final (u, cap) = (s.user, s.userLevel);
    final icon = cap == null ? null : _icons[_ringKey(cap)];
    if (u == null || icon == null) return null;
    return Marker(
      markerId: const MarkerId('toi/vong'),
      position: LatLng(u.lat, u.lon),
      icon: icon,
      anchor: const Offset(0.5, 0.5),
      consumeTapEvents: true,
      zIndexInt: 30,
    );
  }

  /// Vòng nguy hiểm quanh điểm Cao, Rất cao (mục 19): nền mờ là Circle, viền nét đứt là đường gấp khúc
  /// (Circle của Google Maps không có nét đứt).
  void _buildZones(MapScene s) {
    final zones = <Circle>{}, lines = <Polyline>{};
    if (s.dangerRadius > 0) {
      for (final p in s.points.where(isDangerPoint)) {
        final color = Pending.pointRisk[p.level]!.color;
        zones.add(
          Circle(
            circleId: CircleId(p.key),
            center: LatLng(p.lat, p.lon),
            radius: s.dangerRadius,
            fillColor: color.withValues(alpha: AppColors.mapDangerFill),
            strokeWidth: 0,
            zIndex: 3,
          ),
        );
        lines.add(
          Polyline(
            polylineId: PolylineId('vung/${p.key}'),
            points: _ring(p.lat, p.lon, s.dangerRadius),
            color: color,
            width: 2,
            patterns: [PatternItem.dash(12), PatternItem.gap(8)],
            zIndex: 3,
          ),
        );
      }
    }
    _zones = zones;
    _zoneLines = lines;
  }

  /// 48 điểm trên vòng bán kính [meters] quanh (lat, lon).
  static List<LatLng> _ring(double lat, double lon, double meters) {
    const n = 48, perDegree = 111320.0;
    final dLat = meters / perDegree, dLon = meters / (perDegree * math.cos(lat * math.pi / 180));
    return [
      for (var i = 0; i <= n; i++)
        LatLng(lat + dLat * math.sin(2 * math.pi * i / n), lon + dLon * math.cos(2 * math.pi * i / n)),
    ];
  }

  /// Tên thôn là ghim chữ không chạm được; ảnh chữ dựng bất đồng bộ nên thêm sau.
  Future<void> _addLabels(MapScene s, Object markersFor) async {
    final labels = <Marker>{};
    for (final (i, h) in s.hamlets.indexed) {
      if (h.label.isEmpty) continue;
      labels.add(
        Marker(
          markerId: MarkerId('thon/$i'),
          position: LatLng(h.center.lat, h.center.lon),
          icon: await _labelIcon(h.label),
          anchor: const Offset(0.5, 0.5),
          consumeTapEvents: true,
          zIndexInt: 0,
        ),
      );
    }
    if (!mounted || _markersFor != markersFor || labels.isEmpty) return;
    setState(() => _markers = {..._markers, ...labels});
  }

  Set<Polyline> _buildLines(MapScene s) {
    List<LatLng> pts(List<LatLon> r) => [for (final p in r) LatLng(p.lat, p.lon)];
    var i = 0;
    return {
      for (final h in s.hamlets)
        for (final r in h.rings)
          Polyline(
            polylineId: PolylineId('xom/${i++}'),
            points: pts(r),
            color: AppColors.mapHamlet.withValues(alpha: 0.6),
            width: 1,
            patterns: [PatternItem.dash(8), PatternItem.gap(8)],
            zIndex: 1,
          ),
      for (final r in s.border)
        Polyline(
          polylineId: PolylineId('xa/${i++}'),
          points: pts(r),
          color: AppColors.mapCommuneBorder,
          width: 2,
          patterns: [PatternItem.dash(20), PatternItem.gap(12)],
          zIndex: 2,
        ),
    };
  }

  /// Lớp lưới thành một ảnh phủ duy nhất thay cho 11 nghìn đa giác: Google Maps vẽ một ảnh nhẹ hơn nhiều
  /// trên máy 2 GB. Ảnh cạnh dài 640 điểm ảnh, mỗi ô khoảng 4 điểm ảnh.
  Future<void> _renderGrid(GridLayer g, Object gridFor) async {
    final b = g.bounds;
    const long = 640.0;
    final ratio = (b.east - b.west) / (b.north - b.south);
    final size = ratio >= 1 ? Size(long, long / ratio) : Size(long * ratio, long);
    final bytes = await renderPng(size, 1, (c) {
      paintGrid(
        c,
        g.grid,
        g.values,
        g.layer,
        (lon, lat) => Offset(
          (lon - b.west) / (b.east - b.west) * size.width,
          (b.north - lat) / (b.north - b.south) * size.height,
        ),
      );
    });
    if (!mounted || _gridFor != gridFor) return;
    setState(
      () => _overlays = {
        GroundOverlay.fromBounds(
          groundOverlayId: const GroundOverlayId('luoi'),
          image: BytesMapBitmap(bytes, bitmapScaling: MapBitmapScaling.none),
          bounds: LatLngBounds(southwest: LatLng(b.south, b.west), northeast: LatLng(b.north, b.east)),
          transparency: 1 - AppColors.mapGridOpacity,
          clickable: false,
        ),
      },
    );
  }

  LatLngBounds get _extent {
    final e = _scene.extent;
    return LatLngBounds(southwest: LatLng(e.south, e.west), northeast: LatLng(e.north, e.east));
  }

  @override
  Future<void> showExtent() async => _map?.animateCamera(CameraUpdate.newLatLngBounds(_extent, AppSpace.screen));

  @override
  Future<void> moveTo(LatLon p, [double? zoom]) async => _map?.animateCamera(
    zoom == null
        ? CameraUpdate.newLatLng(LatLng(p.lat, p.lon))
        : CameraUpdate.newLatLngZoom(LatLng(p.lat, p.lon), zoom),
  );

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _scene;
    final cam = widget.args.initialCamera;
    final e = s.extent;
    return GoogleMap(
      initialCameraPosition: cam != null
          ? CameraPosition(target: LatLng(cam.lat, cam.lon), zoom: cam.zoom)
          : CameraPosition(target: LatLng((e.south + e.north) / 2, (e.west + e.east) / 2), zoom: 12),
      onMapCreated: (c) {
        _map = c;
        if (cam == null) {
          // Chờ bản đồ có kích thước rồi mới vừa khung cả xã.
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => c.moveCamera(CameraUpdate.newLatLngBounds(_extent, AppSpace.screen)).catchError((_) {}),
          );
        }
        widget.args.onCreated(this);
      },
      mapType: s.offline
          ? MapType.none
          : switch (s.base) {
              MapBase.road => MapType.normal,
              MapBase.satellite => MapType.hybrid,
              MapBase.terrain => MapType.terrain,
            },
      style: s.base == MapBase.road ? _lightStyle : null,
      padding: widget.args.padding,
      markers: {..._markers, ?_userRing(s)},
      polylines: {..._lines, ..._zoneLines},
      circles: _zones,
      groundOverlays: _overlays,
      myLocationEnabled: s.user != null,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      // Bỏ xoay và nghiêng: bớt việc cho máy yếu, bản đồ luôn hướng bắc như ảnh thiết kế.
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      compassEnabled: false,
      buildingsEnabled: false,
      indoorViewEnabled: false,
      minMaxZoomPreference: const MinMaxZoomPreference(minZoom, maxZoom),
      onTap: (_) => widget.args.onTapMap(),
      onCameraMove: (p) => _camera = p,
      onCameraIdle: () {
        if (_camera case final p?) {
          widget.args.onCameraIdle((lat: p.target.latitude, lon: p.target.longitude, zoom: p.zoom));
        }
      },
    );
  }
}
