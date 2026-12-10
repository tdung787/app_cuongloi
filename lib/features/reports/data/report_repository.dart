import '../../../core/data/cache_policy.dart';
import '../../../core/data/providers.dart';
import '../../../core/network/json_api.dart';
import '../../../core/utils/json.dart';
import '../domain/report.dart';

/// Trạng thái một phản ánh theo mã. Mã không có thì lỗi `ApiErrorKind.notFound`.
/// Người dùng đang chờ, nên 429 báo lỗi ngay.
final reportLookupProvider = cachedFamily<ReportLookup, String>(
  (ref, code, force) => ref
      .watch(cachedLoaderProvider)
      .load(
        '/api/phan-anh/${code.toUpperCase()}',
        ttl: CachePolicy.report,
        force: force,
        interactive: true,
        parse: (j) => ReportLookup.fromJson(j! as Json),
      ),
);

/// Gửi phản ánh, trả về mã. [idempotencyKey]: UUID tạo một lần cho mỗi phản ánh (`uuidV4`), lưu cùng bản nháp
/// và gửi y nguyên ở mọi lần thử, để máy chủ không tạo phản ánh trùng khi mạng đứt lúc chờ trả lời.
Future<String> submitReport(JsonApi api, {required String idempotencyKey, required Object data}) async {
  final json = await api.post('/api/phan-anh', data: data, headers: {'Idempotency-Key': idempotencyKey});
  final code = json is Json ? json['ma'] : null;
  if (code is! String) throw const ApiException(ApiErrorKind.badData);
  return code;
}
