import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../catalog/domain/catalog.dart';

/// Trạng thái do máy chủ tính; app không tự tính theo đồng hồ máy.
enum WarningStatus {
  active('dang-hieu-luc', 'Đang hiệu lực'),
  expired('het-hieu-luc', 'Hết hiệu lực'),
  revoked('da-thu-hoi', 'Đã thu hồi');

  const WarningStatus(this.code, this.label);

  final String code;
  final String label;

  static WarningStatus parse(Object? code) => values.firstWhere((s) => s.code == code);
}

CapLevel parseCap(Object? n) => CapLevel.values[n! as int];

/// Bản tin cảnh báo (`GET /api/canh-bao`).
class Warning {
  Warning.fromJson(Json j)
    : id = j['id']! as int,
      type = j['loai']! as String,
      mapLayer = j['lop_du_bao'] as String?,
      level = parseCap(j['cap']),
      title = j['tieu_de']! as String,
      body = j['noi_dung']! as String,
      advice = j['khuyen_cao']! as String,
      areas = parseList(j['khu_vuc'], Hamlet.fromJson),
      wholeCommune = j['toan_xa'] as bool? ?? false,
      validFrom = parseTime(j['hieu_luc_tu']),
      validTo = parseTime(j['hieu_luc_den']),
      issuedAt = parseTime(j['phat_luc']),
      revokedAt = parseTimeOrNull(j['thu_hoi_luc']),
      source = j['nguon']! as String,
      status = WarningStatus.parse(j['trang_thai']);

  final int id;

  /// Loại thiên tai: "Rét hại", "Nguy cơ sạt lở đất".
  final String type;

  /// Khoá lớp dự báo (`khoa` trong `/api/ban-do/du-bao`) để "Xem trên bản đồ" bật đúng lớp.
  final String? mapLayer;
  final CapLevel level;
  final String title;
  final String body;

  /// Khuyến cáo; nhiều dòng thì mỗi dòng là một bước, xem [adviceSteps].
  final String advice;
  final List<Hamlet> areas;
  final bool wholeCommune;
  final DateTime validFrom;
  final DateTime validTo;
  final DateTime issuedAt;
  final DateTime? revokedAt;
  final String source;
  final WarningStatus status;

  /// "Toàn xã" hoặc tên các thôn.
  String get areaText => wholeCommune ? 'Toàn xã' : areas.map((a) => a.name).join(', ');

  List<String> get adviceSteps => [
    for (final line in advice.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
}
