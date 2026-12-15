import '../../../core/utils/json.dart';

/// Thôn, xóm. Nhận diện theo tên: `thon` của `/danh-muc` trùng cột `ten` của bảng `xom` và thuộc tính `ten`
/// của lớp `xom.geojson` (mục 3.1 của docs/doi-chieu-api.md).
class Hamlet {
  const Hamlet(this.name);

  final String name;
}

class PhoneNumber {
  const PhoneNumber(this.number, this.name);

  PhoneNumber.fromJson(Json j)
    : this(core(textOf(j['so']), 'so'), textOf(j['nhan']) ?? textOf(j['ten']) ?? j['so']! as String);

  final String number;
  final String name;
}

/// Số ảnh tối đa của một phản ánh khi danh mục chưa tải được.
const defaultMaxReportPhotos = 4;

/// `GET /api/danh-muc`. Cốt lõi: `thon`.
class Catalog {
  Catalog.fromJson(Json j)
    : hamlets = [
        for (final t in core(j['thon'] is List ? j['thon']! as List : null, 'thon'))
          if (textOf(t) case final name?) Hamlet(name),
      ],
      reportTypes = parseOptionalList(j['loai_phan_anh'], CodeName.fromJson),
      newsCategories = parseOptionalList(j['chuyen_muc'], CodeName.fromJson),
      emergencyNumbers = parseOptionalList(j['so_khan_cap'], PhoneNumber.fromJson),
      maxReportPhotos = intOf(j['anh_toi_da']) ?? defaultMaxReportPhotos,
      // shortcut: so_truc_ban máy chủ chưa có (mục 5); nhận chuỗi số hoặc {so, nhan}, không có thì null.
      dutyPhone = switch (j['so_truc_ban']) {
        final String so when so.isNotEmpty => PhoneNumber(so, 'Trực ban xã'),
        final Map<String, Object?> m => parseOptionalList([m], PhoneNumber.fromJson).firstOrNull,
        _ => null,
      };

  final List<Hamlet> hamlets;

  /// Loại phản ánh, chuyên mục tin; rỗng khi máy chủ không gửi (màn hình dùng danh sách viết sẵn).
  final List<CodeName> reportTypes;
  final List<CodeName> newsCategories;
  final List<PhoneNumber> emergencyNumbers;

  /// Số ảnh tối đa của một phản ánh (`anh_toi_da`).
  final int maxReportPhotos;

  /// Số trực ban xã; null thì ẩn nút "Gọi trực ban xã".
  final PhoneNumber? dutyPhone;
}
