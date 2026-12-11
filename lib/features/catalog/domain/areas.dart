import '../../../core/location/location_service.dart';
import '../../../core/utils/json.dart';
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

/// Tên xóm chứa [p] theo lớp `xom.geojson` (thuộc tính `ten`, trùng tên thôn trong `/danh-muc`). Không dùng `id`.
String? hamletNameAt(Json xom, LatLon p) => (featureAt(xom, p)?['properties'] as Json?)?['ten'] as String?;

/// Tâm (trung bình các đỉnh vòng ngoài) của xóm tên [name]; null khi lớp không có xóm này hoặc xóm chưa có ranh giới.
LatLon? hamletCenter(Json xom, String name) {
  for (final f in (xom['features'] as List? ?? const []).cast<Json>()) {
    if ((f['properties'] as Json?)?['ten'] != name) continue;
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

/// Một điểm đo thời tiết (`/ban-do/thoi-tiet-diem`). Tên điểm đo là tên khu vực trong `khu_vuc` của bản tin.
typedef AreaPoint = ({String name, double lat, double lon});

/// Khu vực của điểm đo gần [p] nhất.
String? nearestArea(Iterable<AreaPoint> points, LatLon p) {
  String? best;
  var bestMeters = double.infinity;
  for (final a in points) {
    final m = distanceMeters(p.lat, p.lon, a.lat, a.lon);
    if (m < bestMeters) (best, bestMeters) = (a.name, m);
  }
  return best;
}

/// Khu vực (tên điểm đo) của vị trí [p], để so với `khu_vuc` của bản tin (mục 3.1 của docs/doi-chieu-api.md).
/// Có [areaOfHamlet] (`khu_vuc_cua_thon` của `/danh-muc`): xóm chứa [p] theo [hamlets], rồi tra khu vực của xóm.
/// Null khi ngoài xã.
String? areaAt(
  LatLon p, {
  required Map<String, String>? areaOfHamlet,
  required Json? hamlets,
  required Json? border,
  required Iterable<AreaPoint> points,
}) {
  if (areaOfHamlet != null) {
    final hamlet = hamlets == null ? null : hamletNameAt(hamlets, p);
    return hamlet == null ? null : areaOfHamlet[hamlet];
  }
  // shortcut: máy chủ chưa có khu_vuc_cua_thon: lấy khu vực của điểm đo gần nhất, khi vị trí nằm trong ranh giới xã.
  // Bỏ khi /danh-muc có khu_vuc_cua_thon.
  if (border == null || featureAt(border, p) == null) return null;
  return nearestArea(points, p);
}

/// Khu vực của xóm [hamlet]: tra `khu_vuc_cua_thon`; chưa có thì điểm đo gần tâm xóm nhất.
String? areaOfHamletName(
  String hamlet, {
  required Map<String, String>? areaOfHamlet,
  required Json? hamlets,
  required Iterable<AreaPoint> points,
}) {
  if (areaOfHamlet != null) return areaOfHamlet[hamlet];
  // shortcut: chưa có khu_vuc_cua_thon: điểm đo gần tâm xóm nhất. Bỏ khi /danh-muc có trường này.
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
