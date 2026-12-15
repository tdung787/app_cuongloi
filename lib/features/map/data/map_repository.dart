import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cache_policy.dart';
import '../../../core/data/cached_loader.dart';
import '../../../core/data/providers.dart';
import '../../../core/network/json_api.dart';
import '../../../core/utils/json.dart';
import '../../catalog/domain/areas.dart';
import '../domain/map_index.dart';
import 'map_prefs.dart';
import '../domain/map_point.dart';
import '../domain/risk.dart';

/// Lớp lưu sẵn để vẽ khi mất mạng (mục Ngoại tuyến).
const offlineLayers = ['ranh-gioi', 'xom', 'diem-sat-lo', 'diem-lu-quet', 'diem-ngap', 'khu-so-tan'];

const _indexPath = '/api/ban-do/lop';
String _layerPath(String key) => '/api/ban-do/lop/$key.geojson';

MapIndex _index(Object? j) => MapIndex.fromJson(j! as Json);

/// Lớp GeoJSON, cốt lõi: `features`. Bỏ riêng đối tượng có hình học sai dạng, để mọi chỗ dùng lớp (bản đồ, tìm thôn,
/// vùng nguy hiểm) đọc toạ độ mà không hỏng cả lớp vì một đối tượng.
Json _geojson(Object? j) {
  final map = j! as Json;
  return {...map, 'features': parseList(map['features'], _feature, 'features')};
}

Json _feature(Json f) {
  final g = f['geometry'];
  if (!f.containsKey('geometry')) throw const FormatException('thiếu geometry');
  // Xóm chưa vẽ ranh giới: geometry null.
  if (g != null && !(g is Json && _validCoordinates(g['coordinates'], _depth[g['type']]))) {
    throw const FormatException('hình học sai dạng');
  }
  return f['properties'] is Json ? f : {...f, 'properties': const <String, Object?>{}};
}

/// Số lớp danh sách bọc quanh một toạ độ.
const _depth = {'Point': 0, 'MultiPoint': 1, 'LineString': 1, 'MultiLineString': 2, 'Polygon': 2, 'MultiPolygon': 3};

bool _validCoordinates(Object? c, int? depth) => switch (depth) {
  null => false,
  0 => c is List && c.length >= 2 && numOf(c[0]) != null && numOf(c[1]) != null,
  _ => c is List && c.isNotEmpty && c.every((e) => _validCoordinates(e, depth - 1)),
};

/// Tải lớp [layer]: giữ theo `version`; máy chủ không gửi `version` thì giữ theo thời hạn.
Stream<Cached<Json>> _loadLayer(CachedLoader loader, MapLayer layer, {bool force = false}) => loader.load(
  _layerPath(layer.key),
  version: layer.version,
  ttl: layer.version == null ? CachePolicy.mapIndex : null,
  force: force,
  parse: _geojson,
);

final mapIndexProvider = cachedProvider<MapIndex>(
  (ref, force) =>
      ref.watch(cachedLoaderProvider).load(_indexPath, ttl: CachePolicy.mapIndex, force: force, parse: _index),
);

/// GeoJSON thô của một lớp, giữ theo `version` trong danh sách lớp.
final layerGeojsonProvider = cachedFamily<Json, String>((ref, key, force) async* {
  final layer = (await ref.watch(mapIndexProvider.future)).data.layer(key);
  if (layer == null) throw const ApiException(ApiErrorKind.notFound);
  yield* _loadLayer(ref.read(cachedLoaderProvider), layer, force: force);
});

/// Lớp app vẽ theo token của đặc tả (ranh giới, thôn, các loại điểm); lớp geojson khác vẽ theo `style` máy chủ.
final builtInLayers = {'ranh-gioi', 'xom', for (final k in PointKind.values) k.layer};

/// Lớp geojson của máy chủ (tên, nhóm, bật mặc định), theo thứ tự của máy chủ. Chưa tải được danh sách lớp thì
/// rỗng: bảng lớp báo chưa tải được, bản đồ vẫn vẽ các lớp đã lưu theo [defaultVisibleLayers].
final geojsonLayersProvider = Provider<List<MapLayer>>(
  (ref) => ref.watch(mapIndexProvider).value?.data.geojsonLayers.toList() ?? const [],
);

/// Khoá của lớp "Thời tiết hiện tại" (icon, nhiệt độ tại điểm đo; không phải lớp của `/api/ban-do/lop`), bật mặc
/// định như web.
const weatherLayerKey = 'thoi-tiet';

/// Khoá các lớp đang hiện: lớp geojson theo lựa chọn của người dùng, không có thì `visible` của máy chủ; cùng lớp
/// [weatherLayerKey].
final shownLayersProvider = Provider<Set<String>>((ref) {
  final prefs = ref.watch(mapPrefsProvider).value ?? const MapPrefs();
  final layers = ref.watch(geojsonLayersProvider);
  return {
    if (prefs.shows(weatherLayerKey, defaultOn: true)) weatherLayerKey,
    if (layers.isEmpty)
      for (final k in defaultVisibleLayers)
        if (prefs.shows(k, defaultOn: true)) k,
    for (final l in layers)
      if (prefs.shows(l.key, defaultOn: l.visible)) l.key,
  };
});

/// Mã lạ đã ghi nhật ký trong phiên này, để mỗi lần tải lại lớp không ghi trùng.
final _loggedUnknown = <String>{};

/// Điểm sạt lở (`diem-sat-lo`), lũ quét (`diem-lu-quet`) hoặc điểm ngập (`diem-ngap`), mức nguy cơ đã đổi sang nhãn.
final riskPointsProvider = FutureProvider.family<List<RiskPoint>, String>((ref, layer) async {
  final geojson = (await ref.watch(layerGeojsonProvider(layer).future)).data;
  final log = ref.read(errorLogProvider);
  return parseRiskPoints(
    geojson,
    layer: layer,
    onUnknown: (message) {
      if (_loggedUnknown.add(message)) log.add(message);
    },
  );
});

/// Điểm sạt lở, lũ quét, điểm ngập và khu sơ tán đủ thuộc tính, cho màn Bản đồ và tìm kiếm.
/// Lớp nào chưa tải được (hoặc máy chủ chưa có) thì bỏ qua lớp đó; mọi lớp đều lỗi thì báo lỗi.
final mapPointsProvider = FutureProvider<List<MapPoint>>((ref) async {
  final out = <MapPoint>[];
  Object? error;
  for (final kind in PointKind.values) {
    try {
      out.addAll(parseMapPoints((await ref.watch(layerGeojsonProvider(kind.layer).future)).data, kind));
    } catch (e) {
      error = e;
    }
  }
  if (out.isEmpty && error != null) throw error;
  return out;
});

/// Tên thôn chứa từng điểm (khoá [MapPoint.key]), theo ranh giới và thuộc tính `ten` của lớp `xom`.
/// Lớp `xom` còn vùng mẫu nên phần lớn điểm chưa có thôn; khi đó dòng phụ chỉ có mô tả vị trí.
final pointHamletsProvider = Provider<Map<String, String>>((ref) {
  final xom = ref.watch(layerGeojsonProvider('xom')).value?.data;
  final points = ref.watch(mapPointsProvider).value;
  if (xom == null || points == null) return const {};
  return {for (final p in points) p.key: ?hamletNameAt(xom, p.position)};
});

/// Tải các lớp [offlineLayers] còn thiếu hoặc đã đổi version vào bộ nhớ đệm. Chỉ ghi đĩa, không giữ trong RAM.
/// Mất mạng thì giữ bản cũ, không báo lỗi.
Future<void> syncOfflineLayers(CachedLoader loader) async {
  final MapIndex index;
  try {
    index = (await loader.load(_indexPath, ttl: CachePolicy.mapIndex, parse: _index).last).data;
  } on ApiException {
    return;
  }
  for (final key in offlineLayers) {
    final layer = index.layer(key);
    if (layer == null) continue;
    try {
      await _loadLayer(loader, layer).drain<void>();
    } on ApiException {
      // thử lại lần mở app sau
    }
  }
}
