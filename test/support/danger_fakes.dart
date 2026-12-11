import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/features/map/domain/map_point.dart';
import 'package:pcttcuongloi/features/warnings/domain/warning.dart';

import 'fakes.dart';
import 'harness.dart';

/// Mét trên một độ vĩ theo bán kính Trái Đất của [distanceMeters].
const _mPerDeg = 6371000 * 3.141592653589793 / 180;

LatLon north(LatLon p, double meters) => (lat: p.lat + meters / _mPerDeg, lon: p.lon);

MapPoint riskPoint(LatLon at, String code, {PointKind kind = PointKind.landslide, int stt = 1}) =>
    MapPoint(kind: kind, id: stt, lat: at.lat, lon: at.lon, props: {'muc_do_nguy_co': code, 'stt': stt});

Json warningJson({
  int id = 1,
  int cap = 2,
  String? layer = 'sat_lo',
  String status = 'dang-hieu-luc',
  List<int> areas = const [2],
  bool wholeCommune = false,
}) => {
  'id': id,
  'loai': layer == 'lu' ? 'Lũ lụt' : 'Nguy cơ sạt lở đất',
  'lop_du_bao': layer,
  'cap': cap,
  'tieu_de': 'Cảnh báo',
  'noi_dung': 'Mưa lớn kéo dài.',
  'khuyen_cao': 'Rời khỏi nhà sát taluy\nKhông đi qua ngầm, tràn\nTheo dõi loa xã\nChuẩn bị đèn pin',
  'khu_vuc': [
    for (final a in areas) {'id': a, 'ten': 'Xóm $a'},
  ],
  'toan_xa': wholeCommune,
  'hieu_luc_tu': '2026-12-10T06:00:00+07:00',
  'hieu_luc_den': '2026-12-12T18:00:00+07:00',
  'phat_luc': '2026-12-10T05:30:00+07:00',
  'thu_hoi_luc': null,
  'nguon': 'Ban Chỉ huy PCTT xã',
  'trang_thai': status,
};

Warning warning({
  int id = 1,
  int cap = 2,
  String? layer = 'sat_lo',
  String status = 'dang-hieu-luc',
  List<int> areas = const [2],
  bool wholeCommune = false,
}) => Warning.fromJson(
  warningJson(id: id, cap: cap, layer: layer, status: status, areas: areas, wholeCommune: wholeCommune),
);

/// Điểm sạt lở #121 mức Cao trong dữ liệu ghi lại (test/data/diem-sat-lo.geojson); máy đứng cách 150 m về phía bắc.
const p121 = (lat: 22.331415, lon: 106.141712);
final me = north(p121, 150);

/// Lớp xóm thay cho dữ liệu mẫu: một vùng (id 2) chứa cả điểm #121 và vị trí máy.
final xomAroundMe = {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'properties': {'id': 2, 'ten': 'Xóm 2'},
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [
            [106.13, 22.32],
            [106.15, 22.32],
            [106.15, 22.34],
            [106.13, 22.34],
            [106.13, 22.32],
          ],
        ],
      },
    },
  ],
};

TestEnv dangerEnv({Map<String, Object?> overrides = const {}, LatLon? at}) => TestEnv(
  api: RecordedApi(overrides: overrides),
  location: FakeLocation(state: LocationAccess.granted, position: at ?? me),
);

/// Bản tin cấp 3 sạt lở đang hiệu lực ở xóm 2, chứa điểm #121 và vị trí máy: bật màn khẩn.
Map<String, Object?> level3() => {
  '/api/ban-do/lop/xom.geojson': xomAroundMe,
  '/api/canh-bao': {
    'data': [warningJson(id: 30, cap: 3)],
  },
};

/// Ở xóm 2: bản tin cấp 2 sạt lở (id 31, bật hộp báo) và bản tin cấp 2 rét hại toàn xã (id 32, chỉ hiện dải cảnh báo).
Map<String, Object?> level2() => {
  '/api/ban-do/lop/xom.geojson': xomAroundMe,
  '/api/canh-bao': {
    'data': [warningJson(id: 32, layer: 'ret', areas: const [], wholeCommune: true), warningJson(id: 31)],
  },
};
