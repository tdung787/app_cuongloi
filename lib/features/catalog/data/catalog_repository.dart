import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../../../core/data/cache_policy.dart';
import '../../../core/data/user_store.dart';
import '../../../core/data/providers.dart';
import '../../../core/data/sample_filter.dart' show isSampleName;
import '../../../core/utils/json.dart';
import '../../../core/utils/text.dart';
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
  // Bản thật: thôn mẫu đã chọn từ trước khi có lưới chặn cũng coi như chưa chọn.
  final drop = ref.watch(cachedLoaderProvider).dropSamples;
  return v is String && !(drop && isSampleName(v)) ? v : null;
});

/// Các điểm đo thời tiết kèm toạ độ (`/ban-do/thoi-tiet-diem`): mỗi điểm đo là một thôn.
final areaPointsProvider = FutureProvider<List<AreaPoint>>((ref) async {
  final points = (await ref.watch(pointsNowProvider.future)).data;
  return [
    for (final p in points)
      if ((p.lat, p.lon) case (final lat?, final lon?)) (name: p.name, lat: lat, lon: lon),
  ];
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

/// Lưu thôn đã chọn. Thôn là điểm thời tiết mặc định (mục 8): thời tiết chuyển ngay sang điểm đo của thôn (cùng tên
/// theo [sameHamlet]; không có thì điểm đo gần tâm xóm nhất), và tải sẵn số liệu điểm đó để mất mạng vẫn có dữ liệu cũ.
Future<void> saveHamlet(WidgetRef ref, Hamlet hamlet) async {
  await ref.read(userStoreProvider).write(UserKey.hamlet, hamlet.name);
  ref.invalidate(myHamletProvider);
  final report = await _readOnce(
    ref,
    weatherProvider(null).future,
  ).then<WeatherReport?>((c) => c.data, onError: (_) => null);
  if (report == null) return;
  var point = report.points.where((p) => sameHamlet(p.name, hamlet.name)).firstOrNull;
  if (point == null) {
    final xom = await _readOnce(
      ref,
      layerGeojsonProvider('xom').future,
    ).then<Json?>((c) => c.data, onError: (_) => null);
    final points = await _readOnce(ref, areaPointsProvider.future).catchError((_) => const <AreaPoint>[]);
    final name = hamletPointName(hamlet.name, hamlets: xom, points: points);
    point = report.points.where((p) => name != null && sameHamlet(p.name, name)).firstOrNull;
  }
  if (point == null) return;
  await ref.read(selectedPointProvider.notifier).select(point.id);
  await _readOnce(ref, weatherProvider(point.id).future).then((_) {}, onError: (_) {});
}
