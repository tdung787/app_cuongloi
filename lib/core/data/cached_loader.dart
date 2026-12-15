import '../cache/json_cache.dart';
import '../network/error_log.dart';
import '../network/json_api.dart';
import 'sample_filter.dart' as samples;

/// Dữ liệu kèm giờ tải về. [offline]: tải mới không được, đang hiện bản đã lưu
/// (màn hình hiện dải "Không có mạng. Đang xem dữ liệu lúc …").
class Cached<T> {
  const Cached(this.data, this.savedAt, {this.offline = false});

  final T data;
  final DateTime savedAt;
  final bool offline;
}

/// Lấy dữ liệu theo thứ tự: bản đã lưu còn hạn → mạng → bản đã lưu cũ.
class CachedLoader {
  CachedLoader({required this.api, required this.cache, this.log, required this.dropSamples, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final JsonApi api;
  final JsonCache cache;
  final ErrorLog? log;

  /// Bản thật: bỏ dữ liệu mẫu của máy chủ trước khi lưu và trước khi đọc. Bản thử giữ nguyên.
  final bool dropSamples;

  /// Phản hồi [body] của [path] sau lưới chặn dữ liệu mẫu ([dropSamples]). Cả phản hồi là một mục mẫu: ném 404.
  Object? screen(String path, Object? body) {
    if (!dropSamples || body == null) return body;
    return samples.dropSamples(path, body) ?? (throw const ApiException(ApiErrorKind.notFound));
  }

  final DateTime Function() _now;

  /// Phát bản đã lưu ngay (mở app không phải chờ mạng), rồi bản mới từ mạng.
  ///
  /// Bản đã lưu còn hạn thì dừng ở đó, trừ khi [force] (kéo để tải lại). Còn hạn nghĩa là:
  /// cùng [version] nếu có truyền, không thì chưa quá [ttl].
  /// Mạng hỏng (mất mạng, 5xx, 429, dữ liệu sai) mà có bản đã lưu: phát lại bản đó với `offline: true`. Chưa có gì thì ném [ApiException].
  /// [store]: false để không lưu (ví dụ kết quả tìm kiếm).
  /// [interactive]: người dùng đang chờ (tra mã): 429 báo lỗi ngay, không hiện bản cũ.
  Stream<Cached<T>> load<T>(
    String path, {
    Map<String, String>? query,
    required T Function(Object? json) parse,
    Duration? ttl,
    String? version,
    bool force = false,
    bool store = true,
    bool interactive = false,
  }) async* {
    assert(ttl != null || version != null || !store, 'cần ttl hoặc version');
    final key = _key(path, query);

    Cached<T>? saved;
    final entry = store ? await cache.read(key) : null;
    if (entry != null) {
      try {
        saved = Cached(parse(screen(path, entry.body)), entry.savedAt);
      } catch (_) {
        // Bản lưu từ phiên bản app cũ không còn đọc được, hoặc là mục mẫu: bỏ qua.
      }
    }

    if (saved != null) {
      final fresh = version != null
          ? entry!.version == version
          : _now().difference(saved.savedAt).abs() < ttl!; // abs: đồng hồ máy lùi giờ thì coi như hết hạn
      if (fresh && !force) {
        yield saved;
        return;
      }
      if (!force) yield saved;
    }

    try {
      final json = screen(path, await api.get(path, query: query, interactive: interactive));
      final T data;
      try {
        data = parse(json);
      } catch (e) {
        await log?.add('dữ liệu sai $key: $e');
        throw const ApiException(ApiErrorKind.badData);
      }
      final now = _now();
      if (store) await cache.write(key, json, version: version, savedAt: now);
      yield Cached(data, now);
    } on ApiException catch (e) {
      // 404 và dữ liệu bị từ chối là câu trả lời thật của máy chủ, không phải mất mạng.
      final answer = e.kind == ApiErrorKind.notFound || e.kind == ApiErrorKind.rejected;
      if (saved == null || answer || (interactive && e.kind == ApiErrorKind.rateLimited)) rethrow;
      yield Cached(saved.data, saved.savedAt, offline: true);
    }
  }

  static String _key(String path, Map<String, String>? query) {
    if (query == null || query.isEmpty) return path;
    final keys = query.keys.toList()..sort();
    return '$path?${keys.map((k) => '$k=${query[k]}').join('&')}';
  }
}
