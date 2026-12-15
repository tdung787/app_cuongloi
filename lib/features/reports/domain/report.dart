import 'package:flutter/widgets.dart' show StringCharacters;

import '../../../core/utils/json.dart';
import '../../catalog/domain/catalog.dart' show defaultMaxReportPhotos;

/// Mã của máy chủ (`trang_thai`); chữ hiện là của app, bỏ qua `trang_thai_nhan`.
enum ReportStatus {
  received('moi', 'Đã tiếp nhận'),
  processing('dang-xu-ly', 'Đang xử lý'),
  done('da-xu-ly', 'Đã xử lý'),
  declined('tu-choi', 'Không xử lý');

  const ReportStatus(this.code, this.label);

  final String code;
  final String label;

  /// Null khi thiếu hoặc là mã lạ.
  static ReportStatus? parse(Object? code) => values.where((s) => s.code == code).firstOrNull;
}

/// `GET /api/phan-anh/{ma}`, cũng là phản hồi khi gửi thành công. Không có ảnh, họ tên, số điện thoại, nội dung.
/// Cốt lõi: `trang_thai`. [code]: mã đã tra.
class ReportLookup {
  ReportLookup.fromJson(Json j, {required this.code})
    : type = _type(j),
      status = core(ReportStatus.parse(j['trang_thai']), 'trang_thai'),
      sentAt = timeOf(j['gui_luc']),
      updatedAt = timeOf(j['cap_nhat_luc']),
      reply = textOf(j['tra_loi']),
      place = textOf(j['vi_tri_mo_ta']);

  /// Tên loại là chữ của danh mục (`loai_phan_anh[].nhan`), máy chủ gửi kèm sẵn ở `loai_nhan`.
  static CodeName? _type(Json j) {
    final key = textOf(j['loai']);
    return key == null ? null : CodeName(key, textOf(j['loai_nhan']) ?? key);
  }

  final String code;
  final CodeName? type;
  final ReportStatus status;
  final DateTime? sentAt;

  /// Lần đổi trạng thái gần nhất (`cap_nhat_luc`); mốc của trạng thái hiện tại lấy giờ này.
  final DateTime? updatedAt;
  final String? reply;
  final String? place;
}

/// Bản nháp và phản ánh chờ gửi có cùng dạng. [key] là Idempotency-Key: tạo khi mở form mới,
/// giữ nguyên qua mọi lần gửi lại, chỉ bỏ khi máy chủ đã trả mã.
class ReportForm {
  ReportForm({
    required this.key,
    this.type,
    this.text = '',
    this.hamletName,
    this.position,
    this.locatedAt,
    this.place = '',
    this.name = '',
    this.phone = '',
    List<String>? photos,
    this.savedAt,
    this.error,
    Map<String, String>? fieldErrors,
  }) : photos = photos ?? [],
       fieldErrors = fieldErrors ?? {};

  factory ReportForm.fromJson(Json j) {
    final pos = j['vi_tri'] as Json?;
    return ReportForm(
      key: j['key']! as String,
      type: j['loai'] == null ? null : CodeName.fromJson(j['loai']! as Json),
      text: j['mo_ta'] as String? ?? '',
      hamletName: j['xom_ten'] as String?,
      position: pos == null
          ? null
          : (
              lat: (pos['lat']! as num).toDouble(),
              lon: (pos['lon']! as num).toDouble(),
              accuracy: (pos['sai_so']! as num).toDouble(),
            ),
      locatedAt: j['lay_vi_tri_luc'] == null ? null : DateTime.parse(j['lay_vi_tri_luc']! as String),
      place: j['vi_tri_mo_ta'] as String? ?? '',
      name: j['ho_ten'] as String? ?? '',
      phone: j['so_dien_thoai'] as String? ?? '',
      photos: [...?(j['anh'] as List?)?.cast<String>()],
      savedAt: j['luu_luc'] == null ? null : DateTime.parse(j['luu_luc']! as String),
      error: j['loi'] as String?,
      fieldErrors: {...?(j['loi_truong'] as Map?)?.cast<String, String>()},
    );
  }

  final String key;
  CodeName? type;
  String text;

  /// Tên thôn, gửi ở trường `thon`.
  String? hamletName;
  ({double lat, double lon, double accuracy})? position;
  DateTime? locatedAt;
  String place;
  String name;
  String phone;

  /// Tên tệp ảnh đã nén cỡ gửi được, tương đối với thư mục ảnh của phản ánh.
  List<String> photos;
  DateTime? savedAt;

  /// Máy chủ từ chối (422) khi app tự gửi từ hàng chờ.
  String? error;
  Map<String, String> fieldErrors;

  bool get isEmpty =>
      type == null &&
      text.trim().isEmpty &&
      position == null &&
      place.trim().isEmpty &&
      name.trim().isEmpty &&
      phone.trim().isEmpty &&
      photos.isEmpty;

  /// "Khu vực 2 · gần cầu tràn": như `vi_tri_mo_ta` máy chủ trả về khi tra mã.
  String get placeText => [?hamletName, if (place.trim().isNotEmpty) place.trim()].join(' · ');

  /// Câu lỗi hiện trên thẻ "Chưa gửi được": lỗi của từng trường rõ hơn câu chung.
  String? get errorText => fieldErrors.values.firstOrNull ?? error;

  /// Các trường chữ của `POST /api/phan-anh` (ảnh gửi riêng ở `anh[]`). Không bao giờ có `website`:
  /// đó là ô bẫy chặn bot của form web, có trường này thì máy chủ từ chối.
  Map<String, String> fields() => {
    'loai': type!.key,
    'noi_dung': text.trim(),
    'thon': ?hamletName,
    if (position != null) ...{'lat': '${position!.lat}', 'lon': '${position!.lon}'},
    if (place.trim().isNotEmpty) 'vi_tri_mo_ta': place.trim(),
    if (name.trim().isNotEmpty) 'ho_ten': name.trim(),
    if (phone.trim().isNotEmpty) 'so_dien_thoai': normalizePhone(phone),
  };

  Json toJson() => {
    'key': key,
    'loai': type == null ? null : {'khoa': type!.key, 'ten': type!.name},
    'mo_ta': text,
    'xom_ten': hamletName,
    'vi_tri': position == null ? null : {'lat': position!.lat, 'lon': position!.lon, 'sai_so': position!.accuracy},
    'lay_vi_tri_luc': locatedAt?.toIso8601String(),
    'vi_tri_mo_ta': place,
    'ho_ten': name,
    'so_dien_thoai': phone,
    'anh': photos,
    'luu_luc': savedAt?.toIso8601String(),
    'loi': error,
    'loi_truong': fieldErrors,
  };
}

/// Phản ánh đã gửi từ máy này: mã, và phần máy chủ không trả khi tra mã (nội dung, ảnh thu nhỏ).
class SentReport {
  const SentReport({
    required this.code,
    this.sentAt,
    this.key,
    this.type,
    this.text,
    this.place,
    this.thumbs = const [],
  });

  /// Bản cũ chỉ lưu mã (chuỗi).
  factory SentReport.fromJson(Object j) => j is String
      ? SentReport(code: j)
      : SentReport(
          code: (j as Json)['ma']! as String,
          sentAt: j['gui_luc'] == null ? null : DateTime.parse(j['gui_luc']! as String),
          key: j['key'] as String?,
          type: j['loai'] == null ? null : CodeName.fromJson(j['loai']! as Json),
          text: j['mo_ta'] as String?,
          place: j['vi_tri_mo_ta'] as String?,
          thumbs: [...?(j['anh'] as List?)?.cast<String>()],
        );

  final String code;

  /// Giờ máy chủ nhận phản ánh (`gui_luc`), không phải giờ thêm vào danh sách. Null khi chưa biết.
  final DateTime? sentAt;

  /// Idempotency-Key đã dùng: mở lại app thấy khoá này thì không gửi lại.
  final String? key;
  final CodeName? type;
  final String? text;
  final String? place;

  /// Ảnh thu nhỏ (cạnh dài khoảng 400) giữ lại sau khi gửi.
  final List<String> thumbs;

  Json toJson() => {
    'ma': code,
    'gui_luc': sentAt?.toIso8601String(),
    'key': key,
    'loai': type == null ? null : {'khoa': type!.key, 'ten': type!.name},
    'mo_ta': text,
    'vi_tri_mo_ta': place,
    'anh': thumbs,
  };
}

const reportTextMin = 10;
const reportTextMax = 3000;

/// Bỏ dấu cách, chấm, gạch: "0912 345 678" → "0912345678".
String normalizePhone(String s) => s.replaceAll(RegExp(r'[\s.\-]'), '');

/// Số di động 10 số hoặc số bàn 11 số bắt đầu bằng 0, hoặc +84 thay cho số 0.
bool validPhone(String s) => RegExp(r'^(0|\+84)\d{9,10}$').hasMatch(normalizePhone(s));

/// Mã phản ánh: 8 ký tự chữ và số (`PhanAnh::newCode()`), không phân biệt hoa thường.
String? normalizeReportCode(String s) {
  final c = s.replaceAll(RegExp(r'\s'), '').toUpperCase();
  return RegExp(r'^[A-Z0-9]{8}$').hasMatch(c) ? c : null;
}

/// Kiểm tra khi bấm "Gửi phản ánh" (mục Lỗi trong form phản ánh). Khoá theo thứ tự trên form.
/// [maxPhotos]: `anh_toi_da` của danh mục.
Map<String, String> validateReport(ReportForm f, {int maxPhotos = defaultMaxReportPhotos}) => {
  if (f.position == null && f.place.trim().isEmpty) 'vi_tri': 'Bật vị trí hoặc ghi địa điểm cụ thể.',
  if (f.type == null) 'loai': 'Chọn loại sự việc.',
  if (f.text.trim().characters.length < reportTextMin) 'mo_ta': 'Mô tả thêm một chút, ít nhất 10 ký tự.',
  if (f.photos.length > maxPhotos) 'anh': 'Chỉ gửi được tối đa $maxPhotos ảnh.',
  if (f.phone.trim().isNotEmpty && !validPhone(f.phone)) 'so_dien_thoai': 'Số điện thoại chưa đúng, ví dụ 0912345678.',
};

/// Lỗi 422 của máy chủ đổi về ô trên form. Khoá lạ (ví dụ thiết bị chưa xác thực) không có ô: hiện ở cuối form.
String formFieldOf(String serverField) => switch (serverField) {
  'loai' => 'loai',
  'noi_dung' => 'mo_ta',
  'lat' || 'lon' || 'thon' || 'vi_tri_mo_ta' => 'vi_tri',
  'so_dien_thoai' => 'so_dien_thoai',
  'ho_ten' => 'ho_ten',
  _ when serverField == 'anh' || serverField.startsWith('anh.') => 'anh',
  _ => '',
};
