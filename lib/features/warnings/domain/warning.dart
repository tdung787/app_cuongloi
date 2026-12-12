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

  static WarningStatus parse(Object? code) => values.firstWhere((s) => s.code == code);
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

CapLevel parseCap(Object? n) => CapLevel.values[n! as int];

/// Bản tin cảnh báo (`GET /api/canh-bao`).
class Warning {
  Warning.fromJson(Json j)
    : id = j['id']! as int,
      kind = WarningKind.parse(j['loai']),
      level = parseCap(j['cap']),
      title = j['tieu_de']! as String,
      shortName = j['ten_ngan'] as String?,
      body = j['noi_dung']! as String,
      advice = j['khuyen_cao']! as String,
      // Máy chủ gắn toạ độ vào tên ("Khu vực 4 (22.296, 106.146)"): bỏ đi để ghép với tên điểm đo và để hiện ra màn hình.
      areas = [for (final a in j['khu_vuc']! as List) areaName(a! as String)],
      validFrom = parseTimeOrNull(j['hieu_luc_tu']),
      validTo = parseTimeOrNull(j['hieu_luc_den']),
      issuedAt = parseTime(j['phat_luc']),
      revokedAt = parseTimeOrNull(j['thu_hoi_luc']),
      source = j['nguon']! as String,
      status = WarningStatus.parse(j['trang_thai']);

  final int id;

  final WarningKind kind;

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

  /// Null là không giới hạn.
  final DateTime? validFrom;
  final DateTime? validTo;
  final DateTime issuedAt;
  final DateTime? revokedAt;
  final String source;
  final WarningStatus status;

  /// "Toàn xã" hoặc tên các thôn.
  bool get wholeCommune => areas.isEmpty;

  /// "Toàn xã" hoặc tên các khu vực.
  String get areaText => wholeCommune ? 'Toàn xã' : areas.join(', ');

  List<String> get adviceSteps => [
    for (final line in advice.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
}

/// Giờ hiệu lực; giờ null là không giới hạn. "Từ 18:00 08/12 đến 18:00 18/12", "Từ 18:00 08/12", "Đến 18:00 18/12".
String validityText(Warning w) {
  final (from, to) = (w.validFrom, w.validTo);
  return switch ((from, to)) {
    (null, null) => 'Không giới hạn',
    (final f?, null) => 'Từ ${hhmm(f)} ${ddmm(f)}',
    (null, final t?) => 'Đến ${hhmm(t)} ${ddmm(t)}',
    (final f?, final t?) => 'Từ ${hhmm(f)} ${ddmm(f)} đến ${hhmm(t)} ${ddmm(t)}',
  };
}
