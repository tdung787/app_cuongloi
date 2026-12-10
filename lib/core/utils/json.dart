typedef Json = Map<String, Object?>;

/// Giờ từ máy chủ (ISO 8601 có múi giờ), đổi sang giờ máy để hiển thị.
DateTime parseTime(Object? v) => DateTime.parse(v! as String).toLocal();

DateTime? parseTimeOrNull(Object? v) => v == null ? null : parseTime(v);

List<T> parseList<T>(Object? v, T Function(Json json) item) => [for (final e in v! as List) item(e as Json)];

/// Danh sách bọc trong `{"data": [...]}`.
List<T> parseData<T>(Object? v, T Function(Json json) item) => parseList((v! as Json)['data'], item);

/// Cặp khoá máy và tên hiển thị: chuyên mục tin, loại phản ánh…
class CodeName {
  const CodeName(this.key, this.name);

  CodeName.fromJson(Json j) : this(j['khoa']! as String, j['ten']! as String);

  final String key;
  final String name;
}
