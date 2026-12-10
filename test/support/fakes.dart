import 'dart:io';

import 'package:pcttcuongloi/core/cache/json_cache.dart';
import 'package:pcttcuongloi/core/network/json_api.dart';

/// Bộ nhớ đệm trong RAM: widget test không chạy được đọc ghi tệp thật trong fake async.
class MemoryCache extends JsonCache {
  MemoryCache() : super(Directory('unused'));

  final entries = <String, CacheEntry>{};

  @override
  Future<CacheEntry?> read(String key) async => entries[key];

  @override
  Future<void> write(String key, Object? body, {String? version, DateTime? savedAt}) async =>
      entries[key] = CacheEntry(body, savedAt ?? DateTime.now(), version);
}

/// API giả: trả [response] hoặc ném [error], đếm số lần gọi.
class FakeApi implements JsonApi {
  Object? response;
  ApiException? error;
  int calls = 0;
  Map<String, String>? lastHeaders;

  @override
  Future<Object?> get(String path, {Map<String, String>? query, bool interactive = false}) async {
    calls++;
    if (error != null) throw error!;
    return response;
  }

  @override
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers}) {
    lastHeaders = headers;
    return get(path);
  }
}
