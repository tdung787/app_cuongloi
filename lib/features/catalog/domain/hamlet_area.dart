import '../../../core/location/location_service.dart';
import '../../../core/utils/json.dart';

/// Id thôn chứa điểm [p] theo lớp ranh giới `xom` (thuộc tính `id` của vùng là id thôn trong danh mục).
/// Null khi điểm nằm ngoài mọi vùng.
int? hamletIdAt(Json geojson, LatLon p) {
  for (final f in (geojson['features'] as List? ?? const []).cast<Json>()) {
    final g = f['geometry'] as Json?;
    final polygons = switch (g?['type']) {
      'Polygon' => [g!['coordinates']! as List],
      'MultiPolygon' => (g!['coordinates']! as List).cast<List>(),
      _ => const <List>[],
    };
    if (polygons.any((rings) => _inPolygon(rings, p))) return (f['properties'] as Json?)?['id'] as int?;
  }
  return null;
}

/// Trong vòng ngoài và không rơi vào lỗ nào.
bool _inPolygon(List rings, LatLon p) =>
    rings.isNotEmpty && _inRing(rings.first, p) && !rings.skip(1).any((r) => _inRing(r, p));

/// Bắn tia theo trục kinh độ, đếm số cạnh cắt.
bool _inRing(Object? ring, LatLon p) {
  final pts = (ring! as List).cast<List>();
  var inside = false;
  for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    final (xi, yi) = ((pts[i][0] as num).toDouble(), (pts[i][1] as num).toDouble());
    final (xj, yj) = ((pts[j][0] as num).toDouble(), (pts[j][1] as num).toDouble());
    if ((yi > p.lat) != (yj > p.lat) && p.lon < (xj - xi) * (p.lat - yi) / (yj - yi) + xi) inside = !inside;
  }
  return inside;
}
