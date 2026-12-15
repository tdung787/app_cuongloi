import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pcttcuongloi/core/cache/json_cache.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/platform/alarm.dart';
import 'package:pcttcuongloi/core/platform/speech.dart';
import 'package:pcttcuongloi/core/network/fixture_json_api.dart';
import 'package:pcttcuongloi/core/network/json_api.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/features/reports/data/report_photos.dart';

import 'forecast_fakes.dart';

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
  Duration? lastTimeout;

  @override
  Future<Object?> get(String path, {Map<String, String>? query, bool interactive = false}) async {
    calls++;
    if (error != null) throw error!;
    return response;
  }

  @override
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers, Duration? timeout}) {
    lastHeaders = headers;
    lastTimeout = timeout;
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

  /// Sai số của vị trí giả, mét.
  double accuracy = 12;

  @override
  Future<LatLon?> current() async => position;

  @override
  Future<GpsFix?> fix() async => position == null ? null : (lat: position!.lat, lon: position!.lon, accuracy: accuracy);

  @override
  Future<void> openSettings() async {}

  final _moves = StreamController<LatLon>.broadcast();

  /// Số người đang theo dõi vị trí (0 khi app chạy nền).
  int get watchers => _watchers;
  int _watchers = 0;

  @override
  Stream<LatLon> watch() {
    late final StreamController<LatLon> c;
    c = StreamController<LatLon>(
      onListen: () {
        _watchers++;
        final sub = _moves.stream.listen(c.add);
        c.onCancel = () {
          _watchers--;
          return sub.cancel();
        };
      },
    );
    return c.stream;
  }

  /// Máy dời tới [p] (như bộ lọc khoảng cách của GPS báo một vị trí mới).
  void moveTo(LatLon p) {
    position = p;
    _moves.add(p);
  }
}

/// Âm báo giả: ghi lại lần bật, tắt.
class FakeAlarm extends Alarm {
  final starts = <bool>[];
  int stops = 0;
  bool get sounding => _sounding;
  bool _sounding = false;

  @override
  Future<void> start({required bool loop}) async {
    starts.add(loop);
    _sounding = loop;
  }

  @override
  Future<void> stop() async {
    stops++;
    _sounding = false;
  }
}

/// API ghi lại từ máy chủ thật (test/data/) cho thời tiết và bản đồ; API "Cần thêm" dùng dữ liệu giả.
/// [overrides]: thay phản hồi theo đường dẫn. [offline]: mọi lần gọi đều mất mạng. [hang]: không bao giờ trả lời.
class RecordedApi implements JsonApi {
  RecordedApi({this.overrides = const {}, this.offline = false, this.hang = false});

  final Map<String, Object?> overrides;
  bool offline;
  bool hang;
  final calls = <String>[];

  /// Giờ của máy chủ giả khi nhận phản ánh: lệch một phút so với giờ máy trong test, để phân biệt.
  DateTime serverNow = DateTime(2026, 12, 10, 14, 16);
  late final _fixture = FixtureJsonApi(now: () => serverNow);
  final _pending = <Completer<Object?>>[];

  /// Gửi phản ánh: [postError] ném lỗi này; [loseResponse] máy chủ nhận và tạo phản ánh rồi mạng đứt
  /// trước khi app nhận mã (treo tới khi [release]). [postKeys]: Idempotency-Key của từng lần gửi.
  ApiException? postError;
  bool loseResponse = false;
  final postKeys = <String?>[];
  final postBodies = <Object?>[];

  /// Số phản ánh máy chủ đã tạo.
  int get created => _fixture.createdCount;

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
    // Khoá có tham số (`/api/video?trang=2`) đứng trước khoá chỉ có đường dẫn.
    final withQuery = query == null || query.isEmpty
        ? null
        : '$path?${query.entries.map((e) => '${e.key}=${e.value}').join('&')}';
    if (withQuery != null && overrides.containsKey(withQuery)) return overrides[withQuery];
    if (overrides.containsKey(path)) return overrides[path];
    final layer = RegExp(r'^/api/ban-do/lop/(.+)\.geojson$').firstMatch(path);
    final values = RegExp(r'^/api/ban-do/du-bao/(gio|ngay|tuan)/(\d+)\.json$').firstMatch(path);
    return switch (path) {
      '/api/ban-do/du-bao' => _file('du-bao.json'),
      '/api/ban-do/du-bao/luoi.geojson' => fakeGrid(),
      _ when values != null => fakeValues(values[1]!, values[2]!),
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
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers, Duration? timeout}) async {
    postKeys.add(headers?['Idempotency-Key']);
    postBodies.add(data);
    if (offline) throw const ApiException(ApiErrorKind.offline);
    if (postError != null) throw postError!;
    final result = await _fixture.post(path, data: data, headers: headers);
    if (loseResponse) return (_pending..add(Completer<Object?>())).last.future;
    return result;
  }
}

/// Ảnh giả: không đọc ghi tệp thật. [nextPick]: đường dẫn ảnh gốc mà máy ảnh hoặc thư viện "trả về".
class FakePhotos extends ReportPhotos {
  FakePhotos() : super(Directory('unused'));

  List<String> nextPick = ['goc-1.jpg'];

  /// Tệp đang có trên "máy".
  final files = <String>{};
  int _n = 0;

  /// Lỗi máy ảnh hoặc thư viện ném ra (ví dụ iOS đã từ chối quyền máy ảnh).
  Object? pickError;
  int picks = 0;

  @override
  Future<List<String>> pick({required bool camera, required int limit}) async {
    picks++;
    if (pickError != null) throw pickError!;
    return nextPick;
  }

  @override
  Future<List<String>> lost() async => const [];

  /// Số lần app dọn ảnh tạm.
  int sweeps = 0;

  @override
  Future<String> store(String reportKey, String rawPath) async {
    final name = '${ReportPhotos.tempDir}/anh${_n++}.jpg';
    files.add(name);
    return name;
  }

  /// Gọi đúng lúc chuyển ảnh, trước khi tệp nằm ở chỗ mới.
  void Function(String name)? onCommit;

  @override
  Future<void> commit(String tempName, String name) async {
    onCommit?.call(name);
    files
      ..remove(tempName)
      ..add(name);
  }

  @override
  Future<bool> exists(String name) async => files.contains(name);

  @override
  Future<void> sweepTemp({Duration olderThan = const Duration(days: 1), DateTime? now}) async => sweeps++;

  @override
  Future<String> thumbnail(String name) async {
    final thumb = name.replaceFirst('.jpg', '_t.jpg');
    files.add(thumb);
    return thumb;
  }

  @override
  Future<void> delete(Iterable<String> names) async => files.removeAll(names);

  @override
  Future<Object> payload(Map<String, String> fields, List<String> photos) async {
    if (!photos.every(files.contains)) throw const FileSystemException('mất ảnh');
    return {'fields': fields, 'anh': photos};
  }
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

/// Phản hồi /api/thoi-tiet có các ngày mưa nhiều chữ số: máy chủ thật ngày 15/12/2026 trả 26,9 và 17,7 mm.
Json wetWeather() {
  final j = jsonDecode(File('test/data/thoi_tiet.json').readAsStringSync()) as Json;
  const rain = [26.9, 17.7, 124.6, 0, 8.3, 10.4];
  final days = (j['ngay']! as List).cast<Json>();
  for (final (i, d) in days.indexed) {
    d['tong_mua'] = rain[i % rain.length];
  }
  return j;
}
