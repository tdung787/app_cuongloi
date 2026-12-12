import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../../../core/data/cache_policy.dart';
import '../../../core/data/user_store.dart';
import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../../map/data/map_repository.dart';
import '../../weather/data/weather_repository.dart';
import '../../weather/domain/weather.dart';
import '../domain/areas.dart';
import '../domain/catalog.dart';

final catalogProvider = cachedProvider<Catalog>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load('/api/danh-muc', ttl: CachePolicy.catalog, force: force, parse: (j) => Catalog.fromJson(j! as Json)),
);

/// Tên thôn người dùng đã chọn (lần mở đầu hoặc tab Thêm); null là chưa chọn.
/// Bản cũ lưu id (số): máy chủ không còn id thôn, coi như chưa chọn.
final myHamletProvider = FutureProvider<String?>((ref) async {
  final v = await ref.watch(userStoreProvider).read(UserKey.hamlet);
  return v is String ? v : null;
});

/// Các điểm đo thời tiết kèm toạ độ (`/ban-do/thoi-tiet-diem`): tên điểm đo là tên khu vực của bản tin.
final areaPointsProvider = FutureProvider<List<AreaPoint>>((ref) async {
  final points = (await ref.watch(pointsNowProvider.future)).data;
  return [for (final p in points) (name: p.name, lat: p.lat, lon: p.lon)];
});

/// Khu vực của thôn đã chọn (mục 3.1 của docs/doi-chieu-api.md); null khi chưa chọn hoặc chưa biết.
final myAreaProvider = FutureProvider<String?>((ref) async {
  final hamlet = await ref.watch(myHamletProvider.future);
  if (hamlet == null) return null;
  final catalog = (await ref.watch(catalogProvider.future)).data;
  if (catalog.areaOfHamlet case final map?) return map[hamlet];
  final xom = await ref.watch(layerGeojsonProvider('xom').future).then<Json?>((c) => c.data, onError: (_) => null);
  final points = await ref.watch(areaPointsProvider.future).catchError((_) => const <AreaPoint>[]);
  return areaOfHamletName(hamlet, areaOfHamlet: null, hamlets: xom, points: points);
});

/// Đọc một lần provider có thể chưa ai nghe: Riverpod 3 tạm dừng provider không có người nghe, nên nghe tạm tới khi xong.
Future<T> _readOnce<T>(WidgetRef ref, ProviderListenable<Future<T>> provider) async {
  final sub = ref.listenManual(provider, (_, _) {});
  try {
    return await sub.read();
  } finally {
    sub.close();
  }
}

/// Lưu thôn đã chọn. Thôn là điểm thời tiết mặc định (mục 8): thời tiết chuyển ngay sang điểm đo của khu vực của thôn,
/// và tải sẵn số liệu điểm đó vào bộ nhớ đệm để mất mạng vẫn có dữ liệu cũ.
Future<void> saveHamlet(WidgetRef ref, Hamlet hamlet) async {
  await ref.read(userStoreProvider).write(UserKey.hamlet, hamlet.name);
  ref.invalidate(myHamletProvider);
  final area = await _readOnce(ref, myAreaProvider.future).catchError((_) => null);
  if (area == null) return;
  final report = await _readOnce(
    ref,
    weatherProvider(null).future,
  ).then<WeatherReport?>((c) => c.data, onError: (_) => null);
  final point = report?.points.where((p) => p.name == area).firstOrNull;
  if (point == null) return;
  await ref.read(selectedPointProvider.notifier).select(point.id);
  await _readOnce(ref, weatherProvider(point.id).future).then((_) {}, onError: (_) {});
}
