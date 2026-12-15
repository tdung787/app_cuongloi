typedef Json = Map<String, Object?>;

// Đọc phản hồi của máy chủ: trường thiếu hoặc sai kiểu cho null để màn hình ẩn đúng phần đó. Trường cốt lõi (liệt kê ở
// docs/api-may-chu.md, mục "Trường cốt lõi") bọc trong [core]: thiếu thì ném lỗi, CachedLoader báo "dữ liệu sai".

/// Chữ khác rỗng; không thì null.
String? textOf(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

double? numOf(Object? v) => v is num && v.isFinite ? v.toDouble() : null;

int? intOf(Object? v) => numOf(v)?.round();

Json? jsonOf(Object? v) => v is Json ? v : null;

/// Trường cốt lõi: không có thì cả đối tượng không dùng được.
T core<T extends Object>(T? value, String field) => value ?? (throw FormatException('thiếu trường cốt lõi "$field"'));

/// Giờ từ máy chủ (ISO 8601 có múi giờ), đổi sang giờ máy để hiển thị.
DateTime? timeOf(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// Ngày `YYYY-MM-DD` (ngày của album, video), không có giờ và múi giờ.
DateTime? dateOf(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Danh sách cốt lõi. Mục thiếu trường cốt lõi của nó thì bỏ riêng mục đó; mọi mục đều hỏng thì ném lỗi, kẻo màn
/// hình báo "chưa có gì" trong khi máy chủ có gửi.
List<T> parseList<T>(Object? v, T Function(Json json) item, [String field = 'items']) {
  final list = core(v is List ? v : null, field);
  final out = <T>[];
  for (final e in list) {
    try {
      out.add(item(e as Json));
    } catch (_) {
      // bỏ riêng mục hỏng
    }
  }
  if (out.isEmpty && list.isNotEmpty) throw FormatException('mọi mục của "$field" thiếu trường cốt lõi');
  return out;
}

/// Danh sách không bắt buộc: thiếu hoặc hỏng hết thì rỗng.
List<T> parseOptionalList<T>(Object? v, T Function(Json json) item) {
  try {
    return parseList(v, item);
  } on FormatException {
    return [];
  }
}

/// Giờ máy chủ theo header `Date` mà [withServerDate] gắn vào phản hồi; null khi không có.
DateTime? serverDateOf(Object? v) => v is Map ? timeOf(v[serverDateKey]) : null;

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
  /// Thiếu tên thì hiện khoá.
  CodeName.fromJson(Json j)
    : this(core(textOf(j['khoa']), 'khoa'), textOf(j['nhan']) ?? textOf(j['ten']) ?? j['khoa']! as String);

  final String key;
  final String name;
}
