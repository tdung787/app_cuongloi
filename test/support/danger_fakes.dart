import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/features/map/domain/map_point.dart';
import 'package:pcttcuongloi/features/warnings/domain/warning.dart';

import 'fakes.dart';
import 'harness.dart';

/// Mét trên một độ vĩ theo bán kính Trái Đất của [distanceMeters].
const _mPerDeg = 6371000 * 3.141592653589793 / 180;

LatLon north(LatLon p, double meters) => (lat: p.lat + meters / _mPerDeg, lon: p.lon);

MapPoint riskPoint(LatLon at, String? code, {PointKind kind = PointKind.landslide, int stt = 1}) =>
    MapPoint(kind: kind, id: stt, lat: at.lat, lon: at.lon, props: {'muc_do_nguy_co': code, 'stt': stt});

/// Thôn của vị trí [me]: xóm chứa vị trí theo ranh giới thật (test/data/xom.geojson là "Vũ Loan"). Bản tin ghi như
/// tên điểm thời tiết ("Thôn Vũ Loan"); app so theo sameHamlet.
const myArea = 'Thôn Vũ Loan';

/// Bản tin dạng máy chủ (`/api/canh-bao`). [kind]: `sat_lo`, `ngap` hoặc `chung`. [areas] rỗng là toàn xã.
Json warningJson({
  int id = 1,
  int cap = 2,
  String kind = 'sat_lo',
  String status = 'dang_hieu_luc',
  List<String> areas = const [myArea],
}) => {
  'id': id,
  'loai': kind,
  'loai_nhan': 'nhãn của máy chủ, app bỏ qua',
  'cap': cap,
  'cap_nhan': 'nhãn của máy chủ',
  'mau': '#000000',
  'tieu_de': 'Cảnh báo',
  'noi_dung': 'Mưa lớn kéo dài.',
  'khuyen_cao': 'Rời khỏi nhà sát taluy\nKhông đi qua ngầm, tràn\nTheo dõi loa xã\nChuẩn bị đèn pin',
  'khu_vuc': areas,
  'hieu_luc_tu': '2026-12-10T06:00:00+07:00',
  'hieu_luc_den': '2026-12-12T18:00:00+07:00',
  'phat_luc': '2026-12-10T05:30:00+07:00',
  'thu_hoi_luc': null,
  'nguon': 'UBND xã Cường Lợi',
  'trang_thai': status,
  'trang_thai_nhan': 'nhãn của máy chủ',
};

Warning warning({
  int id = 1,
  int cap = 2,
  String kind = 'sat_lo',
  String status = 'dang_hieu_luc',
  List<String> areas = const [myArea],
}) => Warning.fromJson(warningJson(id: id, cap: cap, kind: kind, status: status, areas: areas));

/// Điểm sạt lở #121 mức Cao trong dữ liệu ghi lại (test/data/diem-sat-lo.geojson); máy đứng cách 150 m về phía bắc.
const p121 = (lat: 22.331415, lon: 106.141712);
final me = north(p121, 150);

TestEnv dangerEnv({Map<String, Object?> overrides = const {}, LatLon? at}) => TestEnv(
  api: RecordedApi(overrides: overrides),
  location: FakeLocation(state: LocationAccess.granted, position: at ?? me),
);

/// Điểm ngập #152 thật (test/data/diem-ngap.geojson, chưa có mức), cách mọi điểm Cao, Rất cao hơn 3 km.
const p152 = (lat: 22.356992, lon: 106.194068);

/// Bản tin cấp 3 ngập toàn xã, máy cách điểm ngập #152 120 m.
TestEnv floodEnv() => dangerEnv(
  at: north(p152, 120),
  overrides: {
    '/api/canh-bao': {
      'items': [warningJson(id: 60, cap: 3, kind: 'ngap', areas: const [])],
    },
  },
);

/// Bản tin cấp 3 sạt lở đang hiệu lực ở khu vực của máy (gần điểm #121): bật màn khẩn.
Map<String, Object?> level3() => {
  '/api/canh-bao': {
    'items': [warningJson(id: 30, cap: 3)],
  },
};

/// Ở khu vực của máy: bản tin cấp 2 sạt lở (id 31, bật hộp báo) và bản tin cấp 2 chung toàn xã (id 32, chỉ hiện dải).
Map<String, Object?> level2() => {
  '/api/canh-bao': {
    'items': [warningJson(id: 31), warningJson(id: 32, kind: 'chung', areas: const [])],
  },
};
