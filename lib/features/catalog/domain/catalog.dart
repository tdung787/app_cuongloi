import '../../../core/utils/json.dart';

/// Thôn, xóm (bảng `xom`). [weatherPointId]: điểm thời tiết mặc định khi chọn thôn này.
class Hamlet {
  const Hamlet(this.id, this.name, {this.weatherPointId});

  Hamlet.fromJson(Json j) : this(j['id']! as int, j['ten']! as String, weatherPointId: j['diem_thoi_tiet'] as int?);

  final int id;
  final String name;
  final int? weatherPointId;
}

class PhoneNumber {
  const PhoneNumber(this.number, this.name);

  PhoneNumber.fromJson(Json j) : this(j['so']! as String, j['ten']! as String);

  final String number;
  final String name;
}

/// `GET /api/danh-muc`.
class Catalog {
  Catalog.fromJson(Json j)
    : hamlets = parseList(j['xom'], Hamlet.fromJson),
      reportTypes = parseList(j['loai_phan_anh'], CodeName.fromJson),
      newsCategories = parseList(j['chuyen_muc'], CodeName.fromJson),
      emergencyNumbers = parseList(j['so_khan_cap'], PhoneNumber.fromJson),
      dutyPhone = j['so_truc_ban'] == null ? null : PhoneNumber.fromJson(j['so_truc_ban']! as Json);

  final List<Hamlet> hamlets;
  final List<CodeName> reportTypes;
  final List<CodeName> newsCategories;
  final List<PhoneNumber> emergencyNumbers;

  /// Số trực ban xã; null thì ẩn nút "Gọi trực ban xã".
  final PhoneNumber? dutyPhone;
}
