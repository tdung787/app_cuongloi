import 'dart:math' as math;

import '../../../core/location/location_service.dart';
import '../../../core/utils/json.dart';

/// Khu sơ tán (lớp `khu-so-tan`).
class Shelter {
  Shelter.fromFeature(Json f)
    : name = _name(f['properties']! as Json),
      lat = (((f['geometry']! as Json)['coordinates']! as List)[1] as num).toDouble(),
      lon = (((f['geometry']! as Json)['coordinates']! as List)[0] as num).toDouble();

  final String name;
  final double lat;
  final double lon;

  // Dữ liệu khảo sát nhiều khu chưa có tên: dùng số hiệu.
  static String _name(Json p) {
    final number = p['stt'] ?? p['id'];
    return textOf(p['ten'])?.trim() ?? (number == null ? 'Khu sơ tán' : 'Khu sơ tán số $number');
  }

  static List<Shelter> fromGeojson(Json g) => [
    for (final f in g['features']! as List)
      if (((f as Json)['geometry'] as Json?)?['type'] == 'Point') Shelter.fromFeature(f),
  ];
}

/// Khoảng cách theo đường chim bay, mét.
double distanceMeters(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a =
      math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}

/// Khu gần nhất và khoảng cách (mét); null khi danh sách rỗng.
({Shelter shelter, double meters})? nearestShelter(List<Shelter> shelters, LatLon from) {
  ({Shelter shelter, double meters})? best;
  for (final s in shelters) {
    final m = distanceMeters(from.lat, from.lon, s.lat, s.lon);
    if (best == null || m < best.meters) best = (shelter: s, meters: m);
  }
  return best;
}
