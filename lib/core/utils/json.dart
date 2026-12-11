typedef Json = Map<String, Object?>;

/// Giờ từ máy chủ (ISO 8601 có múi giờ), đổi sang giờ máy để hiển thị.
DateTime parseTime(Object? v) => DateTime.parse(v! as String).toLocal();

DateTime? parseTimeOrNull(Object? v) => v == null ? null : parseTime(v);

List<T> parseList<T>(Object? v, T Function(Json json) item) => [for (final e in v! as List) item(e as Json)];

/// Danh sách bọc trong `{"items": [...]}` (kèm `trang`, `so_trang`, `tong` khi có phân trang).
List<T> parseItems<T>(Object? v, T Function(Json json) item) => parseList((v! as Json)['items'], item);

/// Ngày `YYYY-MM-DD` (ngày của album, video), không có giờ và múi giờ.
DateTime parseDate(Object? v) => DateTime.parse(v! as String);

/// Giờ máy chủ theo header `Date` mà [withServerDate] gắn vào phản hồi; null khi không có.
DateTime? serverDateOf(Object? v) => v is Map && v[serverDateKey] is String ? parseTime(v[serverDateKey]) : null;

/// Khoá app tự thêm vào phản hồi dạng đối tượng: giờ máy chủ (header `Date`), ISO 8601. Lưu cùng phản hồi
/// trong bộ nhớ đệm, nên bản đã lưu vẫn biết giờ máy chủ lúc tải.
const serverDateKey = '_gio_may_chu';

/// Gắn [date] (giờ máy chủ) vào [body] khi body là đối tượng JSON.
Object? withServerDate(Object? body, DateTime? date) =>
    body is Map<String, Object?> && date != null ? {...body, serverDateKey: date.toUtc().toIso8601String()} : body;

/// Cặp khoá máy và tên hiển thị: chuyên mục tin, loại phản ánh…
class CodeName {
  const CodeName(this.key, this.name);

  /// Danh mục máy chủ dùng `nhan`; bản nháp đã lưu trên máy từ trước dùng `ten`.
  CodeName.fromJson(Json j) : this(j['khoa']! as String, (j['nhan'] ?? j['ten'])! as String);

  final String key;
  final String name;
}
