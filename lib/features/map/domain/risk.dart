import 'dart:math' as math;

import '../../../core/location/location_service.dart';

/// Mã mức nguy cơ (`muc_do_nguy_co`) đã biết. `thap` và `rat_cao` chờ máy chủ xác nhận (xem docs/api-hop-dong.md).
const riskCodes = {'thap': 'Thấp', 'trung_binh': 'Trung bình', 'cao': 'Cao', 'rat_cao': 'Rất cao'};

/// Nhãn mức nguy cơ theo mã máy chủ; null hay mã lạ là "Chưa đánh giá". Khoá màu nằm ở `Pending.pointRisk`.
String riskLabel(Object? code) => riskCodes[code] ?? 'Chưa đánh giá';

/// Một điểm sạt lở, lũ quét hoặc điểm ngập trên bản đồ.
class RiskPoint {
  const RiskPoint({required this.id, required this.lat, required this.lon, required this.level, required this.layer});

  final Object? id;
  final double lat;
  final double lon;

  /// Nhãn mức nguy cơ, khoá của `Pending.pointRisk`.
  final String level;

  /// Khoá lớp (`diem-sat-lo`, `diem-lu-quet`, `diem-ngap`): quyết định hình ghim (`Pending.pointShapes`).
  final String layer;
}

/// Đọc điểm của lớp [layer]. Mã mức nguy cơ lạ vẫn hiện "Chưa đánh giá" và báo qua [onUnknown] kèm mã và id điểm.
List<RiskPoint> parseRiskPoints(
  Map<String, Object?> geojson, {
  required String layer,
  required void Function(String message) onUnknown,
}) {
  final out = <RiskPoint>[];
  for (final f in (geojson['features'] as List? ?? const []).cast<Map<String, Object?>>()) {
    final g = f['geometry'] as Map<String, Object?>?;
    if (g?['type'] != 'Point') continue;
    final c = g!['coordinates']! as List;
    final props = (f['properties'] as Map<String, Object?>?) ?? const {};
    final code = props['muc_do_nguy_co'];
    if (code != null && !riskCodes.containsKey(code)) {
      onUnknown('Mã mức nguy cơ lạ "$code" ở điểm id=${props['id']} (lớp $layer)');
    }
    out.add(
      RiskPoint(
        id: props['id'],
        lat: (c[1] as num).toDouble(),
        lon: (c[0] as num).toDouble(),
        level: riskLabel(code),
        layer: layer,
      ),
    );
  }
  return out;
}

const _metersPerDegreeLat = 111320.0;

typedef GeoBounds = ({double west, double south, double east, double north});

/// Khung nhìn vuông bao [me] và [other] (có lề), bán kính không nhỏ hơn [minRadiusM] mét.
GeoBounds focusBounds(LatLon me, LatLon? other, {required double minRadiusM}) {
  final o = other ?? me;
  final cLat = (me.lat + o.lat) / 2, cLon = (me.lon + o.lon) / 2;
  final kx = math.cos(cLat * math.pi / 180); // kinh độ co lại theo vĩ độ
  final reach = math.max((me.lat - o.lat).abs(), (me.lon - o.lon).abs() * kx) / 2 * 1.3; // lề 30% cho ghim
  final half = math.max(minRadiusM / _metersPerDegreeLat, reach);
  return (west: cLon - half / kx, south: cLat - half, east: cLon + half / kx, north: cLat + half);
}
