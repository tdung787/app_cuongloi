/// Gốc địa chỉ API công khai.
const apiBase = 'https://pcttcuongloi.girc.edu.vn';

enum ApiErrorKind {
  /// Không có mạng, hết thời gian chờ.
  offline,

  /// Lỗi máy chủ (5xx): xử lý như mất mạng.
  server,

  /// Vẫn quá giới hạn (429) sau khi đã đợi và thử lại.
  rateLimited,

  /// 404: ví dụ mã phản ánh không có.
  notFound,

  /// 4xx khác: dữ liệu gửi lên bị từ chối, [ApiException.message] là lý do của máy chủ.
  rejected,

  /// Máy chủ trả về dữ liệu không đúng dạng.
  badData,
}

class ApiException implements Exception {
  const ApiException(this.kind, {this.status, this.message, this.errors = const {}, this.retryAfter});

  final ApiErrorKind kind;
  final int? status;
  final String? message;

  /// Lỗi 422 theo từng trường (kiểu Laravel), lấy câu đầu của mỗi trường: `{"noi_dung": "...", "anh.1": "..."}`.
  final Map<String, String> errors;

  /// 429: thời gian máy chủ bảo đợi (header `Retry-After`), null khi không có header.
  final Duration? retryAfter;

  @override
  String toString() =>
      'ApiException(${kind.name}${status == null ? '' : ', $status'}${message == null ? '' : ', $message'})';
}

/// Nơi lấy JSON: máy chủ thật ([HttpJsonApi]) hoặc dữ liệu giả ([FixtureJsonApi]).
/// Lỗi luôn ném ra dưới dạng [ApiException].
abstract interface class JsonApi {
  /// [interactive]: người dùng đang chờ kết quả (tra mã). Gặp 429 thì báo lỗi ngay,
  /// không đợi theo `Retry-After` như khi tải dữ liệu nền.
  Future<Object?> get(String path, {Map<String, String>? query, bool interactive = false});

  /// Luôn là thao tác người dùng đang chờ (gửi form): 429 báo lỗi ngay.
  /// [timeout]: thời gian chờ trả lời khác mặc định (trợ lý AI có thể trả lời chậm vài chục giây).
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers, Duration? timeout});
}
