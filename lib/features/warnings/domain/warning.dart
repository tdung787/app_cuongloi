import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/text.dart';

/// Trạng thái do máy chủ tính; app không tự tính theo đồng hồ máy. Chữ là của app, bỏ qua `trang_thai_nhan`.
enum WarningStatus {
  active('dang_hieu_luc', 'Đang hiệu lực'),

  /// Đã phát, chưa tới giờ hiệu lực: chỉ hiện trong danh sách Cảnh báo (mục 3.2 của docs/doi-chieu-api.md).
  upcoming('chua_hieu_luc', 'Chưa hiệu lực'),
  expired('het_hieu_luc', 'Hết hiệu lực'),
  revoked('da_thu_hoi', 'Đã thu hồi');

  const WarningStatus(this.code, this.label);

  final String code;
  final String label;

  /// Null khi thiếu hoặc là mã lạ.
  static WarningStatus? parse(Object? code) => values.where((s) => s.code == code).firstOrNull;
}

/// Loại bản tin (`loai`). [mapLayer]: lớp dự báo tương ứng (nút "Xem trên bản đồ", vùng nguy hiểm), suy từ loại vì
/// máy chủ không gửi `lop_du_bao`. Chữ là của app, bỏ qua `loai_nhan`.
enum WarningKind {
  landslide('sat_lo', 'Nguy cơ sạt lở đất', 'sat_lo'),

  /// Ngập, lũ quét.
  flood('ngap', 'Ngập, lũ quét', 'lu'),

  /// Rét, nắng nóng, hạn hán…: không gắn với địa điểm, không có lớp dự báo; tên lấy theo tiêu đề bản tin.
  general('chung', null, null);

  const WarningKind(this.code, this.label, this.mapLayer);

  final String code;
  final String? label;
  final String? mapLayer;

  /// Mã lạ coi như cảnh báo chung.
  static WarningKind parse(Object? code) => values.firstWhere((k) => k.code == code, orElse: () => general);
}

/// Null khi thiếu hoặc ngoài 0 đến 3.
CapLevel? parseCap(Object? n) => CapLevel.values.where((c) => c.number == n).firstOrNull;

/// Danh sách bản tin. Bản tin thiếu trường cốt lõi thì bỏ riêng bản đó. Nhưng khi bản bị bỏ có thể đang hiệu lực mà
/// không còn bản nào khác đang hiệu lực thì ném lỗi: báo "Chưa tải được dữ liệu", không để màn hình trông như bình yên.
List<Warning> parseWarnings(Object? v, String field) {
  final out = <Warning>[];
  var lost = false;
  for (final e in core(v is List ? v : null, field)) {
    try {
      out.add(Warning.fromJson(e as Json));
    } catch (_) {
      final status = e is Json ? WarningStatus.parse(e['trang_thai']) : null;
      if (status == null || status == WarningStatus.active) lost = true;
    }
  }
  if (lost && !out.any((w) => w.status == WarningStatus.active)) {
    throw FormatException('bản tin trong "$field" thiếu trường cốt lõi');
  }
  return out;
}

/// Tên khu vực của bản tin; null khi thiếu, sai kiểu hoặc có tên không đọc được.
/// Máy chủ gắn toạ độ vào tên ("Khu vực 4 (22.296, 106.146)"): bỏ đi để ghép với tên điểm đo và để hiện ra màn hình.
List<String>? _areas(Object? v) =>
    v is List && v.every((a) => textOf(a) != null) ? [for (final a in v) areaName(a! as String)] : null;

/// Giờ hiệu lực đọc được: có trường, và là null (không giới hạn) hoặc giờ đúng dạng.
bool _validTimeField(Json j, String field) => j.containsKey(field) && (j[field] == null || timeOf(j[field]) != null);

/// Bản tin cảnh báo (`GET /api/canh-bao`). Cốt lõi: `id`, `cap`, `trang_thai`.
class Warning {
  Warning.fromJson(Json j)
    : id = core(intOf(j['id']), 'id'),
      kind = WarningKind.parse(j['loai']),
      kindKnown = WarningKind.values.any((k) => k.code == j['loai']),
      level = core(parseCap(j['cap']), 'cap'),
      title = textOf(j['tieu_de']) ?? WarningKind.parse(j['loai']).label ?? 'Bản tin cảnh báo',
      shortName = textOf(j['ten_ngan']),
      body = textOf(j['noi_dung']) ?? '',
      advice = textOf(j['khuyen_cao']) ?? '',
      areas = _areas(j['khu_vuc']) ?? const [],
      areasKnown = _areas(j['khu_vuc']) != null,
      validFrom = timeOf(j['hieu_luc_tu']),
      validTo = timeOf(j['hieu_luc_den']),
      validityKnown = _validTimeField(j, 'hieu_luc_tu') && _validTimeField(j, 'hieu_luc_den'),
      issuedAt = timeOf(j['phat_luc']),
      revokedAt = timeOf(j['thu_hoi_luc']),
      source = textOf(j['nguon']),
      status = core(WarningStatus.parse(j['trang_thai']), 'trang_thai');

  final int id;

  final WarningKind kind;

  /// False khi máy chủ gửi thiếu hoặc sai `loai`: [kind] là cảnh báo chung, nhưng cấp 3 thì vẫn bật hộp báo (mục 19).
  final bool kindKnown;

  /// Loại thiên tai: "Nguy cơ sạt lở đất"; cảnh báo chung (rét hại…) dùng tiêu đề.
  String get type => kind.label ?? title;

  /// Tên trên dải cảnh báo Trang chủ: như [type] nhưng ưu tiên `ten_ngan` thay cho tiêu đề.
  String get shortType => kind.label ?? shortName ?? title;

  /// Khoá lớp dự báo (`khoa` trong `/api/ban-do/du-bao`) để "Xem trên bản đồ" bật đúng lớp.
  String? get mapLayer => kind.mapLayer;
  final CapLevel level;
  final String title;

  /// `ten_ngan`, máy chủ sẽ bổ sung; chưa có thì null.
  final String? shortName;
  final String body;

  /// Khuyến cáo; nhiều dòng thì mỗi dòng là một bước, xem [adviceSteps].
  final String advice;

  /// Tên khu vực (tên 7 điểm đo thời tiết), không phải tên xóm. Rỗng là toàn xã.
  final List<String> areas;

  /// False khi máy chủ gửi thiếu hoặc sai `khu_vuc`: không hiện khu vực, nhưng vẫn báo như bản tin toàn xã (thà báo
  /// thừa còn hơn bỏ sót).
  final bool areasKnown;

  /// Null là không giới hạn, hoặc không rõ khi [validityKnown] là false.
  final DateTime? validFrom;
  final DateTime? validTo;
  final bool validityKnown;
  final DateTime? issuedAt;
  final DateTime? revokedAt;
  final String? source;
  final WarningStatus status;

  /// Áp cho mọi thôn.
  bool get wholeCommune => areas.isEmpty;

  /// "Toàn xã" hoặc tên các khu vực; null khi không rõ khu vực.
  String? get areaText => !areasKnown ? null : (wholeCommune ? 'Toàn xã' : areas.join(', '));

  List<String> get adviceSteps => [
    for (final line in advice.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
}

/// Giờ hiệu lực; giờ null là không giới hạn. "Từ 18:00 08/12 đến 18:00 18/12", "Từ 18:00 08/12", "Đến 18:00 18/12".
/// Null khi không rõ giờ: ẩn dòng hiệu lực, không ghi bừa "Không giới hạn".
String? validityText(Warning w) {
  final (from, to) = (w.validFrom, w.validTo);
  return switch ((from, to)) {
    (null, null) => w.validityKnown ? 'Không giới hạn' : null,
    (final f?, null) => 'Từ ${hhmm(f)} ${ddmm(f)}',
    (null, final t?) => 'Đến ${hhmm(t)} ${ddmm(t)}',
    (final f?, final t?) => 'Từ ${hhmm(f)} ${ddmm(f)} đến ${hhmm(t)} ${ddmm(t)}',
  };
}
