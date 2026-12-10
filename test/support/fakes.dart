import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pcttcuongloi/core/cache/json_cache.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/platform/speech.dart';
import 'package:pcttcuongloi/core/network/fixture_json_api.dart';
import 'package:pcttcuongloi/core/network/json_api.dart';

/// Bộ nhớ đệm trong RAM: widget test không chạy được đọc ghi tệp thật trong fake async.
class MemoryCache extends JsonCache {
  MemoryCache() : super(Directory('unused'));

  final entries = <String, CacheEntry>{};

  @override
  Future<CacheEntry?> read(String key) async => entries[key];

  @override
  Future<List<String>> keys() async => entries.keys.toList();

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

/// Kho dữ liệu người dùng trong RAM.
class MemoryUserStore extends UserStore {
  MemoryUserStore() : super(Directory('unused'));

  final values = <UserKey, Object?>{};

  @override
  Future<Object?> read(UserKey key) async => values[key];

  @override
  Future<void> write(UserKey key, Object? value) async => values[key] = value;

  @override
  Future<void> delete(UserKey key) async => values.remove(key);
}

/// Vị trí giả.
class FakeLocation extends LocationService {
  FakeLocation({this.state = LocationAccess.askable, this.position, this.grantOnRequest = true});

  LocationAccess state;
  LatLon? position;
  bool grantOnRequest;
  int requests = 0;

  @override
  Future<LocationAccess> access() async => state;

  @override
  Future<LocationAccess> request() async {
    requests++;
    if (grantOnRequest) state = LocationAccess.granted;
    return state;
  }

  @override
  Future<LatLon?> current() async => position;

  @override
  Future<void> openSettings() async {}
}

/// API ghi lại từ máy chủ thật (test/data/) cho thời tiết và bản đồ; API "Cần thêm" dùng dữ liệu giả.
/// [overrides]: thay phản hồi theo đường dẫn. [offline]: mọi lần gọi đều mất mạng. [hang]: không bao giờ trả lời.
class RecordedApi implements JsonApi {
  RecordedApi({this.overrides = const {}, this.offline = false, this.hang = false});

  final Map<String, Object?> overrides;
  bool offline;
  bool hang;
  final calls = <String>[];
  final _fixture = FixtureJsonApi();
  final _pending = <Completer<Object?>>[];

  /// Cho các lần gọi đang treo kết thúc bằng lỗi mất mạng, để gỡ app không để lại Future dở dang.
  void release() {
    hang = false;
    for (final c in _pending) {
      c.completeError(const ApiException(ApiErrorKind.offline));
    }
    _pending.clear();
  }

  static Object? _file(String name) => jsonDecode(File('test/data/$name').readAsStringSync());

  @override
  Future<Object?> get(String path, {Map<String, String>? query, bool interactive = false}) async {
    calls.add(
      query == null || query.isEmpty ? path : '$path?${query.entries.map((e) => '${e.key}=${e.value}').join('&')}',
    );
    if (hang) return (_pending..add(Completer<Object?>())).last.future;
    if (offline) throw const ApiException(ApiErrorKind.offline);
    if (overrides.containsKey(path)) return overrides[path];
    final layer = RegExp(r'^/api/ban-do/lop/(.+)\.geojson$').firstMatch(path);
    return switch (path) {
      '/api/thoi-tiet' => _file('thoi_tiet.json'),
      '/api/ban-do/thoi-tiet-diem' => _file('thoi_tiet_diem.json'),
      '/api/ban-do/lop' => _file('lop.json'),
      _ when layer != null && File('test/data/${layer.group(1)}.geojson').existsSync() => _file(
        '${layer.group(1)}.geojson',
      ),
      _ when FixtureJsonApi.handles(path) => _fixture.get(path, query: query),
      _ => throw const ApiException(ApiErrorKind.notFound),
    };
  }

  @override
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers}) =>
      _fixture.post(path, data: data, headers: headers);
}

/// Giọng đọc giả: ghi lại các đoạn được đọc; [available] false như máy không có giọng tiếng Việt.
class FakeSpeaker extends Speaker {
  bool available = true;
  final spoken = <List<String>>[];
  int stops = 0;

  @override
  Future<bool> speak(List<String> parts) async {
    if (!available) return false;
    spoken.add(parts);
    return true;
  }

  @override
  Future<void> stop() async => stops++;
}
