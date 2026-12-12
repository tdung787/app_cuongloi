import '../../../core/utils/json.dart';

/// Thôn, xóm. Nhận diện theo tên: `thon` của `/danh-muc` trùng cột `ten` của bảng `xom` và thuộc tính `ten`
/// của lớp `xom.geojson` (mục 3.1 của docs/doi-chieu-api.md).
class Hamlet {
  const Hamlet(this.name);

  final String name;
}

class PhoneNumber {
  const PhoneNumber(this.number, this.name);

  PhoneNumber.fromJson(Json j) : this(j['so']! as String, (j['nhan'] ?? j['ten'])! as String);

  final String number;
  final String name;
}

/// Số ảnh tối đa của một phản ánh khi danh mục chưa tải được.
const defaultMaxReportPhotos = 4;

/// `GET /api/danh-muc`.
class Catalog {
  Catalog.fromJson(Json j)
    : hamlets = [for (final t in j['thon']! as List) Hamlet(t! as String)],
      reportTypes = parseList(j['loai_phan_anh'], CodeName.fromJson),
      newsCategories = parseList(j['chuyen_muc'], CodeName.fromJson),
      emergencyNumbers = parseList(j['so_khan_cap'], PhoneNumber.fromJson),
      maxReportPhotos = (j['anh_toi_da'] as num?)?.toInt() ?? defaultMaxReportPhotos,
      // shortcut: so_truc_ban và khu_vuc_cua_thon máy chủ chưa có (mục 5); nhận chuỗi số hoặc {so, nhan}, không có thì null.
      dutyPhone = switch (j['so_truc_ban']) {
        final String so when so.isNotEmpty => PhoneNumber(so, 'Trực ban xã'),
        final Map<String, Object?> m => PhoneNumber.fromJson(m),
        _ => null,
      },
      areaOfHamlet = j['khu_vuc_cua_thon'] is Map ? (j['khu_vuc_cua_thon']! as Map).cast<String, String>() : null;

  final List<Hamlet> hamlets;
  final List<CodeName> reportTypes;
  final List<CodeName> newsCategories;
  final List<PhoneNumber> emergencyNumbers;

  /// Số ảnh tối đa của một phản ánh (`anh_toi_da`).
  final int maxReportPhotos;

  /// Số trực ban xã; null thì ẩn nút "Gọi trực ban xã".
  final PhoneNumber? dutyPhone;

  /// `{tên xóm: tên khu vực}`; null khi máy chủ chưa có trường này.
  final Map<String, String>? areaOfHamlet;
}
