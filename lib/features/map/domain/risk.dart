import 'dart:math' as math;

import '../../../core/location/location_service.dart';

/// Nhãn mức nguy cơ của điểm theo mã máy chủ (`muc_do_nguy_co`); null hay mã lạ là "Chưa đánh giá".
/// Khoá màu nằm ở `Pending.pointRisk`.
String riskLabel(Object? code) => switch (code) {
  'thap' => 'Thấp',
  'trung_binh' => 'Trung bình',
  'cao' => 'Cao',
  'rat_cao' => 'Rất cao',
  _ => 'Chưa đánh giá',
};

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
