import '../../../core/location/location_service.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/text.dart';
import '../../map/domain/shelters.dart' show distanceMeters;

/// Đối tượng vùng (Polygon, MultiPolygon) đầu tiên của [geojson] chứa điểm [p]; null khi không vùng nào chứa.
Json? featureAt(Json geojson, LatLon p) {
  for (final f in (geojson['features'] as List? ?? const []).cast<Json>()) {
    final g = f['geometry'] as Json?;
    final polygons = switch (g?['type']) {
      'Polygon' => [g!['coordinates']! as List],
      'MultiPolygon' => (g!['coordinates']! as List).cast<List>(),
      _ => const <List>[],
    };
    if (polygons.any((rings) => _inPolygon(rings, p))) return f;
  }
  return null;
}

/// Tên xóm chứa [p] theo lớp `xom.geojson` (thuộc tính `ten`). Không dùng `id`.
String? hamletNameAt(Json xom, LatLon p) => (featureAt(xom, p)?['properties'] as Json?)?['ten'] as String?;

/// Lớp xóm có ranh giới vùng (Polygon, MultiPolygon) cho ít nhất một xóm.
bool hasBoundaries(Json xom) => (xom['features'] as List? ?? const []).cast<Json>().any(
  (f) => const {'Polygon', 'MultiPolygon'}.contains((f['geometry'] as Json?)?['type']),
);

/// Tâm (trung bình các đỉnh vòng ngoài) của xóm tên [name] (so theo [sameHamlet]); null khi lớp không có xóm này
/// hoặc xóm chưa có ranh giới.
LatLon? hamletCenter(Json xom, String name) {
  for (final f in (xom['features'] as List? ?? const []).cast<Json>()) {
    final ten = (f['properties'] as Json?)?['ten'];
    if (ten is! String || !sameHamlet(ten, name)) continue;
    final g = f['geometry'] as Json?;
    final outer = switch (g?['type']) {
      'Polygon' => [(g!['coordinates']! as List).first as List],
      'MultiPolygon' => [for (final poly in (g!['coordinates']! as List).cast<List>()) poly.first as List],
      _ => const <List>[],
    };
    final pts = [for (final ring in outer) ...ring.cast<List>()];
    if (pts.isEmpty) return null;
    final lon = pts.fold(0.0, (s, c) => s + (c[0] as num)) / pts.length;
    final lat = pts.fold(0.0, (s, c) => s + (c[1] as num)) / pts.length;
    return (lat: lat, lon: lon);
  }
  return null;
}

/// Một điểm đo thời tiết (`/ban-do/thoi-tiet-diem`). Mỗi điểm đo là một thôn ("Thôn Bản Cằm").
typedef AreaPoint = ({String name, double lat, double lon});

/// Tên điểm đo gần [p] nhất.
String? nearestArea(Iterable<AreaPoint> points, LatLon p) {
  String? best;
  var bestMeters = double.infinity;
  for (final a in points) {
    final m = distanceMeters(p.lat, p.lon, a.lat, a.lon);
    if (m < bestMeters) (best, bestMeters) = (a.name, m);
  }
  return best;
}

/// Thôn của vị trí [p], để so với `khu_vuc` của bản tin ([sameHamlet]). Null khi ngoài xã.
/// Lớp xóm có ranh giới: xóm chứa [p]. Chỗ không có ranh giới xóm (lớp chưa có, hoặc thiếu một vài xóm) mà vẫn trong
/// ranh giới xã: tên điểm đo gần nhất.
String? areaAt(LatLon p, {required Json? hamlets, required Json? border, required Iterable<AreaPoint> points}) {
  if (hamlets != null && hasBoundaries(hamlets)) {
    final name = hamletNameAt(hamlets, p);
    if (name != null) return name;
  }
  if (border == null || featureAt(border, p) == null) return null;
  return nearestArea(points, p);
}

/// Điểm đo của thôn [hamlet]: điểm cùng tên ([sameHamlet]); không có thì điểm đo gần tâm xóm nhất.
String? hamletPointName(String hamlet, {required Json? hamlets, required Iterable<AreaPoint> points}) {
  for (final a in points) {
    if (sameHamlet(a.name, hamlet)) return a.name;
  }
  final center = hamlets == null ? null : hamletCenter(hamlets, hamlet);
  return center == null ? null : nearestArea(points, center);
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
