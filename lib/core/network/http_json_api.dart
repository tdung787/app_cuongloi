import 'dart:io' show HttpDate, HttpException;

import 'package:dio/dio.dart';

import '../utils/json.dart';

import 'error_log.dart';
import 'json_api.dart';

/// Gọi API thật qua dio. Tải dữ liệu nền gặp 429 thì đợi theo `Retry-After` rồi tự thử lại, không báo người dùng.
class HttpJsonApi implements JsonApi {
  HttpJsonApi({Dio? dio, this.log, this.maxRetryWait = const Duration(seconds: 60)})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: apiBase,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 30), // giữa hai gói dữ liệu, đủ cho 3G chập chờn
              headers: {'Accept': 'application/json'},
            ),
          );

  final Dio dio;
  final ErrorLog? log;
  final Duration maxRetryWait;
  static const _maxRetries = 2;

  @override
  Future<Object?> get(String path, {Map<String, String>? query, bool interactive = false}) =>
      _send(() => dio.get<Object?>(path, queryParameters: query), waitOnLimit: !interactive);

  @override
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers, Duration? timeout}) => _send(
    () => dio.post<Object?>(
      path,
      data: data,
      options: Options(headers: headers, receiveTimeout: timeout),
    ),
    waitOnLimit: false,
  );

  Future<Object?> _send(Future<Response<Object?>> Function() call, {required bool waitOnLimit}) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final res = await call();
        return withServerDate(res.data, _date(res.headers.value('date')));
      } on DioException catch (e) {
        final res = e.response;
        if (waitOnLimit && res?.statusCode == 429 && attempt < _maxRetries) {
          await Future<void>.delayed(_retryAfter(res!));
          continue;
        }
        final error = _map(e);
        if (error.kind == ApiErrorKind.server) {
          await log?.add('${error.status ?? 'chứng chỉ'} ${e.requestOptions.path}');
        }
        throw error;
      }
    }
  }

  static DateTime? _date(String? header) {
    try {
      return header == null ? null : HttpDate.parse(header);
    } on FormatException catch (_) {
      return null;
    } on HttpException catch (_) {
      return null;
    }
  }

  Duration _retryAfter(Response<Object?> res) {
    final seconds = int.tryParse(res.headers.value('retry-after') ?? '') ?? 5;
    final wait = Duration(seconds: seconds.clamp(1, 3600));
    return wait > maxRetryWait ? maxRetryWait : wait;
  }

  ApiException _map(DioException e) {
    final status = e.response?.statusCode;
    switch (e.type) {
      case DioExceptionType.badResponse:
        break;
      case DioExceptionType.badCertificate:
        return const ApiException(ApiErrorKind.server);
      default: // hết giờ, không kết nối được, bị huỷ
        return ApiException(ApiErrorKind.offline, message: e.message);
    }
    if (status == 404) return const ApiException(ApiErrorKind.notFound, status: 404);
    if (status == 429) {
      final seconds = int.tryParse(e.response?.headers.value('retry-after') ?? '');
      return ApiException(
        ApiErrorKind.rateLimited,
        status: 429,
        retryAfter: seconds == null ? null : Duration(seconds: seconds.clamp(1, 3600)),
      );
    }
    // Hai lần gửi cùng Idempotency-Key trùng nhau: máy chủ đang tạo phản ánh, thử lại sau như mất mạng.
    if (status == 409) return const ApiException(ApiErrorKind.offline, status: 409);
    if (status != null && status >= 500) return ApiException(ApiErrorKind.server, status: status);
    final body = e.response?.data;
    final message = body is Map ? body['message']?.toString() : null; // lỗi kiểm tra dữ liệu kiểu Laravel
    final errors = body is Map ? body['errors'] : null;
    return ApiException(
      ApiErrorKind.rejected,
      status: status,
      message: message,
      errors: {
        if (errors is Map)
          for (final e in errors.entries)
            if (e.value is List && (e.value as List).isNotEmpty) '${e.key}': '${(e.value as List).first}',
      },
    );
  }
}
