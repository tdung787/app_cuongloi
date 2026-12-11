import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cache_policy.dart';
import '../../../core/data/cached_loader.dart';
import '../../../core/data/providers.dart';
import '../../../core/network/json_api.dart';
import '../../../core/utils/json.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/hamlet_area.dart';
import '../domain/map_index.dart';
import '../domain/map_point.dart';
import '../domain/risk.dart';

/// Lớp lưu sẵn để vẽ khi mất mạng (mục Ngoại tuyến).
const offlineLayers = ['ranh-gioi', 'xom', 'diem-sat-lo', 'diem-ngap', 'khu-so-tan'];

const _indexPath = '/api/ban-do/lop';
String _layerPath(String key) => '/api/ban-do/lop/$key.geojson';

MapIndex _index(Object? j) => MapIndex.fromJson(j! as Json);

Json _geojson(Object? j) {
  final map = j! as Json;
  if (map['features'] is! List) throw const FormatException('thiếu features');
  return map;
}

final mapIndexProvider = cachedProvider<MapIndex>(
  (ref, force) =>
      ref.watch(cachedLoaderProvider).load(_indexPath, ttl: CachePolicy.mapIndex, force: force, parse: _index),
);

/// GeoJSON thô của một lớp, giữ theo `version` trong danh sách lớp.
final layerGeojsonProvider = cachedFamily<Json, String>((ref, key, force) async* {
  final version = (await ref.watch(mapIndexProvider.future)).data.versionOf(key);
  if (version == null) throw const ApiException(ApiErrorKind.notFound);
  yield* ref.read(cachedLoaderProvider).load(_layerPath(key), version: version, force: force, parse: _geojson);
});

/// Mã lạ đã ghi nhật ký trong phiên này, để mỗi lần tải lại lớp không ghi trùng.
final _loggedUnknown = <String>{};

/// Điểm sạt lở (`diem-sat-lo`) hoặc điểm ngập (`diem-ngap`), mức nguy cơ đã đổi sang nhãn.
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

/// Điểm sạt lở, điểm ngập và khu sơ tán đủ thuộc tính, cho màn Bản đồ và tìm kiếm.
/// Lớp nào chưa tải được thì bỏ qua lớp đó; cả ba đều lỗi thì báo lỗi.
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

/// Tên thôn chứa từng điểm (khoá [MapPoint.key]), theo ranh giới lớp `xom` và tên trong danh mục.
/// Lớp `xom` còn vùng mẫu nên phần lớn điểm chưa có thôn; khi đó dòng phụ chỉ có mô tả vị trí.
final pointHamletsProvider = Provider<Map<String, String>>((ref) {
  final xom = ref.watch(layerGeojsonProvider('xom')).value?.data;
  final names = {for (final h in ref.watch(catalogProvider).value?.data.hamlets ?? const []) h.id: h.name};
  final points = ref.watch(mapPointsProvider).value;
  if (xom == null || points == null || names.isEmpty) return const {};
  return {for (final p in points) p.key: ?names[hamletIdAt(xom, p.position)]};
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
    final version = index.versionOf(key);
    if (version == null) continue;
    try {
      await loader.load(_layerPath(key), version: version, parse: _geojson).drain<void>();
    } on ApiException {
      // thử lại lần mở app sau
    }
  }
}
