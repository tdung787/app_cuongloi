import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cache_policy.dart';
import '../../../core/data/providers.dart';
import '../../../core/network/json_api.dart';
import '../../../core/utils/json.dart';
import '../domain/forecast.dart';

const _indexPath = '/api/ban-do/du-bao';
const _gridPath = '/api/ban-do/du-bao/luoi.geojson';

final forecastIndexProvider = cachedProvider<ForecastIndex>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load(_indexPath, ttl: CachePolicy.forecast, force: force, parse: (j) => ForecastIndex.fromJson(j! as Json)),
);

/// Lưới dự báo, chỉ tải khi bật lớp lưới lần đầu. `luoi.geojson` nặng 2,7 MB nên máy chỉ lưu bản gọn
/// (toạ độ góc dạng nhị phân, khoảng 350 KB) theo `phien_ban`, lần sau mở app không phải tải và đọc lại.
final forecastGridProvider = FutureProvider<ForecastGrid>((ref) async {
  final version = (await ref.watch(forecastIndexProvider.future)).data.gridVersion;
  if (version == null) throw const ApiException(ApiErrorKind.notFound);
  final cache = ref.read(jsonCacheProvider);
  final saved = await cache.read(_gridPath);
  if (saved != null && saved.version == version) {
    try {
      final j = saved.body! as Json;
      final bytes = base64Decode(j['goc']! as String);
      return ForecastGrid((j['tay']! as num).toDouble(), (j['nam']! as num).toDouble(), bytes.buffer.asFloat32List());
    } catch (_) {
      // bản lưu hỏng: tải lại
    }
  }
  final grid = ForecastGrid.fromGeojson(await ref.read(jsonApiProvider).get(_gridPath, query: {'v': version}));
  await cache.write(_gridPath, {
    'tay': grid.west,
    'nam': grid.south,
    'goc': base64Encode(grid.corners.buffer.asUint8List()),
  }, version: version);
  return grid;
});

/// Tệp giá trị của từng mốc. Mỗi tệp giờ khoảng 300 KB và chỉ dùng khi xem, nên không lưu xuống máy;
/// giữ trong RAM [capacity] mảng gần nhất (chỉ lớp đang xem, mỗi mảng khoảng 44 KB) để kéo qua lại
/// và phát không tải lại.
class ForecastValues {
  ForecastValues(this._api, {this.capacity = 30});

  final JsonApi _api;
  final int capacity;
  final _lru = <String, Future<Int32List?>>{}; // giữ thứ tự thêm: phần tử đầu là cũ nhất
  final _done = <String>{};

  static String _key(ForecastLayer layer, ForecastFrame f) =>
      '${layer.key}@${f.time.millisecondsSinceEpoch}/${f.version}';

  /// Đã có trong RAM, hiện ngay không phải chờ.
  bool has(ForecastLayer layer, ForecastFrame f) => _done.contains(_key(layer, f));

  Future<Int32List?> load(ForecastLayer layer, ForecastFrame f) {
    final key = _key(layer, f);
    final hit = _lru.remove(key);
    if (hit != null) return _lru[key] = hit;
    final future = _api
        .get(ForecastIndex.valuesPath(layer.period, f), query: {'v': f.version})
        .then((json) => parseValues(json, layer.key));
    _lru[key] = future;
    future.then<void>(
      (_) => _done.add(key),
      onError: (Object _) {
        if (identical(_lru[key], future)) _lru.remove(key); // lỗi mạng: lần sau thử lại
      },
    );
    while (_lru.length > capacity) {
      _done.remove(_lru.keys.first);
      _lru.remove(_lru.keys.first);
    }
    return future;
  }
}

final forecastValuesProvider = Provider((ref) => ForecastValues(ref.watch(jsonApiProvider)));

/// Giá trị của một lớp ở một mốc, dạng để màn hình `watch`.
final forecastFrameValuesProvider = FutureProvider.autoDispose.family<Int32List?, (ForecastLayer, ForecastFrame)>(
  (ref, arg) => ref.read(forecastValuesProvider).load(arg.$1, arg.$2),
);
