import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../data/map_prefs.dart';
import '../domain/forecast.dart';
import '../domain/map_point.dart';
import '../domain/risk.dart';
import 'google_map_canvas.dart';

/// Vòng của một vùng (kinh độ, vĩ độ); xóm chưa vẽ ranh giới (geometry null) thì rỗng.
List<List<LatLon>> ringsOf(Json? geometry) {
  if (geometry == null) return const [];
  List<LatLon> ring(List r) => [
    for (final p in r) (lat: ((p as List)[1] as num).toDouble(), lon: (p[0] as num).toDouble()),
  ];
  final c = geometry['coordinates']! as List;
  return switch (geometry['type']) {
    'Polygon' => [for (final r in c) ring(r as List)],
    'MultiPolygon' => [
      for (final poly in c)
        for (final r in poly as List) ring(r as List),
    ],
    _ => const [],
  };
}

/// Ranh giới một thôn và chỗ đặt tên (giữa khung bao của vòng lớn nhất).
class HamletShape {
  HamletShape(this.label, this.rings) : center = _center(rings);

  final String label;
  final List<List<LatLon>> rings;
  final LatLon center;

  static LatLon _center(List<List<LatLon>> rings) {
    final main = rings.reduce((a, b) => a.length >= b.length ? a : b);
    final lats = main.map((p) => p.lat), lons = main.map((p) => p.lon);
    return (
      lat: (lats.reduce(math.min) + lats.reduce(math.max)) / 2,
      lon: (lons.reduce(math.min) + lons.reduce(math.max)) / 2,
    );
  }
}

/// Lớp lưới đang xem: lưới, giá trị của mốc đang chọn, thang màu của lớp.
class GridLayer {
  const GridLayer(this.grid, this.values, this.layer);

  final ForecastGrid grid;
  final Int32List values;
  final ForecastLayer layer;

  GeoBounds get bounds => (west: grid.west, south: grid.south, east: grid.east, north: grid.north);
}

/// Những gì vẽ trên bản đồ. Màn Bản đồ dựng lại khi dữ liệu đổi; lớp vẽ tự so sánh để chỉ gửi phần đổi.
class MapScene {
  const MapScene({
    required this.extent,
    this.border = const [],
    this.hamlets = const [],
    this.points = const [],
    this.selected,
    this.grid,
    this.user,
    this.userLevel,
    this.dangerRadius = 0,
    this.base = MapBase.road,
    this.offline = false,
  });

  /// Khung cả xã ([MapIndex.extent]).
  final GeoBounds extent;

  /// Ranh giới xã.
  final List<List<LatLon>> border;
  final List<HamletShape> hamlets;
  final List<MapPoint> points;
  final MapPoint? selected;
  final GridLayer? grid;
  final LatLon? user;

  /// Vị trí của tôi đang trong vùng nguy hiểm: chấm vị trí có thêm vòng màu cấp này (mục 19).
  final CapLevel? userLevel;

  /// Bán kính vòng nguy hiểm (mét) quanh điểm Cao, Rất cao trong [points]; 0 thì không vẽ.
  final double dangerRadius;
  final MapBase base;

  /// Mất mạng: không tải bản đồ nền, chỉ vẽ lớp đã lưu trên nền trống.
  final bool offline;
}

/// Điều khiển góc nhìn của bản đồ.
abstract interface class MapCanvasController {
  /// Xem toàn xã.
  Future<void> showExtent();

  /// Đưa [p] vào giữa phần bản đồ không bị che; [zoom] null thì giữ mức phóng.
  Future<void> moveTo(LatLon p, [double? zoom]);
}

/// Tham số dựng lớp vẽ bản đồ.
class MapCanvasArgs {
  const MapCanvasArgs({
    required this.scene,
    required this.padding,
    required this.onCreated,
    required this.onTapPoint,
    required this.onTapMap,
    required this.onCameraIdle,
    this.initialCamera,
  });

  final MapScene scene;

  /// Phần bản đồ bị dải chip và thanh thời gian che: tâm nhìn và logo Google nằm trong phần còn lại.
  final EdgeInsets padding;
  final MapCamera? initialCamera;
  final ValueChanged<MapCanvasController> onCreated;
  final ValueChanged<MapPoint> onTapPoint;
  final VoidCallback onTapMap;
  final ValueChanged<MapCamera> onCameraIdle;
}

typedef MapCanvasBuilder = Widget Function(MapCanvasArgs args);

/// Lớp vẽ bản đồ: Google Maps; test thay bằng nền vẽ tay ([PaintedMapCanvas]) vì Google Maps không chạy trong test.
final mapCanvasProvider = Provider<MapCanvasBuilder>(
  (ref) =>
      (args) => GoogleMapCanvas(args: args),
);

/// Mức phóng khi bay tới một điểm (mục 11) và khi về vị trí của tôi.
const pointZoom = 17.0;
const myLocationZoom = 15.0;
const minZoom = 10.0;
const maxZoom = 19.0;
