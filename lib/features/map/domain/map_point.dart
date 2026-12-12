import '../../../core/location/location_service.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/text.dart';
import '../../media/domain/media.dart';
import 'risk.dart';

/// Loại điểm trên màn Bản đồ: khoá lớp, tên dùng trong tiêu đề và kết quả tìm kiếm.
enum PointKind {
  landslide('diem-sat-lo', 'Điểm sạt lở'),
  flashFlood('diem-lu-quet', 'Điểm lũ quét'),
  flood('diem-ngap', 'Điểm ngập'),
  shelter('khu-so-tan', 'Khu sơ tán');

  const PointKind(this.layer, this.label);
  final String layer;
  final String label;
}

/// Một điểm khảo sát (sạt lở, lũ quét, ngập) hoặc khu sơ tán, giữ đủ thuộc tính cho bảng chi tiết và tìm kiếm.
class MapPoint {
  MapPoint({required this.kind, required this.id, required this.lat, required this.lon, required this.props})
    : stt = (props['stt'] as num?)?.toInt(),
      level = kind == PointKind.shelter ? null : riskLabel(props['muc_do_nguy_co']);

  final PointKind kind;
  final Object? id;
  final double lat;
  final double lon;
  final Json props;

  /// Số hiệu hiện trên web (#122).
  final int? stt;

  /// Nhãn mức nguy cơ (khoá của `Pending.pointRisk`); khu sơ tán không có.
  final String? level;

  LatLon get position => (lat: lat, lon: lon);

  /// Khoá duy nhất trên cả bản đồ (id chỉ duy nhất trong một lớp).
  String get key => '${kind.layer}/$id';

  String? _text(String field) {
    final v = props[field];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  String? get name => _text('ten');
  String? get place => _text('vi_tri_mo_ta');
  String? get slope => _text('taluy');
  String? get gradient => props['do_doc_ghi_nhan']?.toString();
  String? get cover => _text('lop_phu');
  String? get status => _text('hien_trang');
  String? get affected => _text('doi_tuong_anh_huong');
  String? get note => _text('ghi_chu');
  String? get keeper => _text('nguoi_phu_trach');
  String? get phone => _text('dien_thoai');
  int? get capacity => (props['suc_chua'] as num?)?.toInt();
  DateTime? get surveyedAt =>
      props['chup_luc'] is String ? DateTime.tryParse(props['chup_luc']! as String)?.toLocal() : null;

  List<Photo> get photos => [
    for (final a in (props['anh'] as List?) ?? const [])
      if (a is Json && a['u'] is String && a['t'] is String) Photo.fromJson(a),
  ];

  /// "Điểm sạt lở #122"; khu sơ tán có tên thì dùng tên.
  String get title {
    if (kind == PointKind.shelter && name != null) return name!;
    return stt == null ? kind.label : '${kind.label} #$stt';
  }

  /// Dòng tìm kiếm: "#122 - Taluy đường giao thông". Dữ liệu khảo sát hầu như chưa có tên.
  String get searchTitle {
    final text = name ?? place ?? slope ?? kind.label;
    return stt == null ? text : '#$stt - $text';
  }

  /// Chữ để tìm (tên, mô tả vị trí, hiện trạng, ghi chú, loại taluy), đã bỏ dấu.
  late final String haystack = foldVi([name, place, status, note, slope].whereType<String>().join(' '));
}

/// Điểm của một lớp; bỏ qua đối tượng không phải Point.
List<MapPoint> parseMapPoints(Json geojson, PointKind kind) => [
  for (final f in ((geojson['features'] as List?) ?? const []).cast<Json>())
    if ((f['geometry'] as Json?)?['type'] == 'Point')
      MapPoint(
        kind: kind,
        id: (f['properties'] as Json?)?['id'] ?? f['id'],
        lon: (((f['geometry']! as Json)['coordinates']! as List)[0] as num).toDouble(),
        lat: (((f['geometry']! as Json)['coordinates']! as List)[1] as num).toDouble(),
        props: (f['properties'] as Json?) ?? const {},
      ),
];

/// Kết quả tìm kiếm trên bản đồ: một điểm, hoặc một toạ độ người dùng gõ.
sealed class MapSearchHit {
  const MapSearchHit();
}

class PointHit extends MapSearchHit {
  const PointHit(this.point);
  final MapPoint point;
}

class CoordHit extends MapSearchHit {
  const CoordHit(this.position);
  final LatLon position;
}

const searchMinChars = 2;
const searchMaxRows = 12;

final _coord = RegExp(r'^(-?\d{1,3}(?:[.,]\d+)?)\s*[,;\s]\s*(-?\d{1,3}(?:[.,]\d+)?)$');
final _coordDot = RegExp(r'^(-?\d{1,3}(?:\.\d+)?)\s*[,;\s]\s*(-?\d{1,3}(?:\.\d+)?)$');
final _number = RegExp(r'^#?\s*(\d+)$');

/// "22.33, 106.14", "22.33 106.14" hoặc "22,33; 106,14". Gõ ngược kinh độ trước cũng nhận.
LatLon? parseCoord(String q) {
  final m = _coordDot.firstMatch(q) ?? _coord.firstMatch(q);
  if (m == null) return null;
  var a = double.parse(m[1]!.replaceAll(',', '.')), b = double.parse(m[2]!.replaceAll(',', '.'));
  if (a.abs() > 90 && b.abs() <= 90) (a, b) = (b, a);
  if (a.abs() > 90 || b.abs() > 180) return null;
  return (lat: a, lon: b);
}

/// Tìm theo mục 11: từ 2 ký tự, không phân biệt dấu. Số hiệu ("#122", "122") đưa điểm đó lên đầu;
/// toạ độ thì có dòng "Đến toạ độ …". Tối đa [searchMaxRows] dòng.
List<MapSearchHit> searchMap(String query, List<MapPoint> points) {
  final raw = query.trim();
  if (raw.length < searchMinChars) return const [];
  final out = <MapSearchHit>[];
  if (parseCoord(raw) case final c?) out.add(CoordHit(c));
  final number = int.tryParse(_number.firstMatch(raw)?[1] ?? '');
  if (number != null) out.addAll(points.where((p) => p.stt == number).map(PointHit.new));
  final q = foldVi(raw);
  for (final p in points) {
    if (out.length >= searchMaxRows) break;
    if (p.stt != number && p.haystack.contains(q)) out.add(PointHit(p));
  }
  return out.take(searchMaxRows).toList();
}
