import '../../../core/utils/json.dart';

enum ReportStatus {
  received('da-tiep-nhan', 'Đã tiếp nhận'),
  processing('dang-xu-ly', 'Đang xử lý'),
  done('da-xu-ly', 'Đã xử lý'),
  declined('khong-xu-ly', 'Không xử lý');

  const ReportStatus(this.code, this.label);

  final String code;
  final String label;

  static ReportStatus parse(Object? code) => values.firstWhere((s) => s.code == code);
}

/// `GET /api/phan-anh/{ma}`. Không có ảnh, họ tên, số điện thoại, nội dung (giống trang tra cứu trên web).
class ReportLookup {
  ReportLookup.fromJson(Json j)
    : code = j['ma']! as String,
      type = CodeName.fromJson(j['loai']! as Json),
      status = ReportStatus.parse(j['trang_thai']),
      sentAt = parseTime(j['created_at']),
      updatedAt = parseTimeOrNull(j['xu_ly_luc']),
      reply = j['tra_loi'] as String?,
      place = j['vi_tri_mo_ta'] as String?;

  final String code;
  final CodeName type;
  final ReportStatus status;
  final DateTime sentAt;

  /// Giờ cập nhật cuối; mốc của trạng thái hiện tại lấy giờ này.
  final DateTime? updatedAt;
  final String? reply;
  final String? place;
}
