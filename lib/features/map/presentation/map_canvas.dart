import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../danger/domain/danger.dart';
import '../data/map_prefs.dart';
import '../domain/forecast.dart';
import '../domain/map_index.dart';
import '../domain/map_point.dart';
import '../domain/risk.dart';
import '../domain/shelters.dart' show distanceMeters;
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

/// Một đối tượng của lớp vẽ theo kiểu máy chủ ([OverlayLayer]).
class OverlayFeature {
  OverlayFeature({required this.props, this.polygons = const [], this.lines = const [], this.points = const []});

  final Json props;

  /// Vùng: mỗi phần tử là các vòng của một đa giác (vòng đầu là vòng ngoài).
  final List<List<List<LatLon>>> polygons;
  final List<List<LatLon>> lines;
  final List<LatLon> points;
}

/// Lớp đối tượng khác do máy chủ khai báo trong `/api/ban-do/lop` (dân cư, lớp mới thêm sau): app vẽ theo
/// `style` của máy chủ, chạm vào điểm thì xem các thuộc tính trong `fields`.
class OverlayLayer {
  OverlayLayer(this.meta, Json geojson)
    : features = [for (final f in ((geojson['features'] as List?) ?? const []).whereType<Json>()) ?_feature(f)];

  final MapLayer meta;
  final List<OverlayFeature> features;

  /// Chấm nhỏ (nhà dân cư) vẽ dưới, không chạm được.
  bool get dots => meta.style.geometry == 'dot';

  /// Tên của đối tượng: thuộc tính `label_field`, hoặc `ten`; không có thì tên lớp.
  String titleOf(OverlayFeature f) {
    final v = f.props[meta.labelField ?? 'ten'];
    return v is String && v.trim().isNotEmpty ? v.trim() : meta.label;
  }

  static OverlayFeature? _feature(Json f) {
    final g = f['geometry'] as Json?;
    final c = g?['coordinates'];
    if (c is! List) return null;
    LatLon pt(Object? p) {
      final xy = p! as List;
      return (lat: (xy[1] as num).toDouble(), lon: (xy[0] as num).toDouble());
    }

    List<LatLon> line(Object? l) => [for (final p in l! as List) pt(p)];
    List<List<LatLon>> poly(Object? r) => [for (final ring in r! as List) line(ring)];
    final props = (f['properties'] as Json?) ?? const {};
    return switch (g!['type']) {
      'Point' => OverlayFeature(props: props, points: [pt(c)]),
      'MultiPoint' => OverlayFeature(props: props, points: line(c)),
      'LineString' => OverlayFeature(props: props, lines: [line(c)]),
      'MultiLineString' => OverlayFeature(props: props, lines: [for (final l in c) line(l)]),
      'Polygon' => OverlayFeature(props: props, polygons: [poly(c)]),
      'MultiPolygon' => OverlayFeature(props: props, polygons: [for (final r in c) poly(r)]),
      _ => null,
    };
  }
}

/// Nhãn thời tiết hiện tại tại một điểm đo (`/api/ban-do/thoi-tiet-diem`): icon và nhiệt độ.
class WeatherPin {
  const WeatherPin({required this.name, required this.lat, required this.lon, required this.temp, required this.icon});

  final String name;
  final double lat;
  final double lon;
  final double temp;
  final IconData icon;

  LatLon get position => (lat: lat, lon: lon);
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
    this.overlays = const [],
    this.weather = const [],
    this.probe,
    this.selected,
    this.grid,
    this.user,
    this.userLevel,
    this.severeFlood = const {},
    this.base = MapBase.road,
    this.offline = false,
  });

  /// Khung cả xã ([MapIndex.extent]).
  final GeoBounds extent;

  /// Ranh giới xã.
  final List<List<LatLon>> border;
  final List<HamletShape> hamlets;
  final List<MapPoint> points;

  /// Lớp vẽ theo kiểu máy chủ (dân cư, lớp mới), theo thứ tự của máy chủ.
  final List<OverlayLayer> overlays;

  /// Lớp "Thời tiết hiện tại" (rỗng khi tắt).
  final List<WeatherPin> weather;

  /// Chỗ vừa chạm để xem giá trị ô lưới.
  final LatLon? probe;
  final MapPoint? selected;
  final GridLayer? grid;
  final LatLon? user;

  /// Vị trí của tôi đang trong vùng nguy hiểm: chấm vị trí có thêm vòng màu cấp này (mục 19).
  final CapLevel? userLevel;

  /// Khoá các điểm ngập đang có bản tin ngập cấp 3: chưa có mức cũng có vòng nguy hiểm.
  final Set<String> severeFlood;
  final MapBase base;

  /// Mất mạng: không tải bản đồ nền, chỉ vẽ lớp đã lưu trên nền trống.
  final bool offline;

  /// Vòng nguy hiểm (mục 19) cần vẽ ở mức phóng [zoom]: từ [Pending.dangerZoneZoom] thì mọi vòng, nhìn xa hơn thì chỉ
  /// vòng của điểm trong [Pending.dangerZoneNearUser] quanh vị trí của tôi, cho đỡ rối.
  List<({MapPoint point, double radius, Color color})> dangerZones(double zoom) => [
    for (final p in points)
      if (dangerRadiusOf(p, severe: severeFlood.contains(p.key)) case final radius?)
        if (zoom >= Pending.dangerZoneZoom || _nearUser(p))
          (point: p, radius: radius, color: Pending.pointRisk[p.level]?.color ?? Pending.floodPointColor),
  ];

  bool _nearUser(MapPoint p) {
    final u = user;
    return u != null && distanceMeters(u.lat, u.lon, p.lat, p.lon) <= Pending.dangerZoneNearUser;
  }
}

/// Điều khiển góc nhìn của bản đồ.
abstract interface class MapCanvasController {
  /// Xem toàn xã.
  Future<void> showExtent();

  /// Đưa [p] vào giữa phần bản đồ không bị che; [zoom] null thì giữ mức phóng.
  Future<void> moveTo(LatLon p, [double? zoom]);

  /// Vừa khung [bounds] (khung bao một thôn).
  Future<void> fitBounds(GeoBounds bounds);
}

/// Tham số dựng lớp vẽ bản đồ.
class MapCanvasArgs {
  const MapCanvasArgs({
    required this.scene,
    required this.padding,
    required this.onCreated,
    required this.onTapPoint,
    required this.onTapFeature,
    required this.onTapWeather,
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

  /// Chạm vào điểm của một lớp vẽ theo kiểu máy chủ.
  final void Function(OverlayLayer layer, OverlayFeature feature) onTapFeature;

  /// Chạm vào nhãn thời tiết của một điểm đo.
  final ValueChanged<WeatherPin> onTapWeather;

  /// Chạm vào chỗ trống trên bản đồ (không trúng ghim), kèm toạ độ chỗ chạm.
  final ValueChanged<LatLon> onTapMap;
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
