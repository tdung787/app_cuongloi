import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cache_policy.dart';
import '../../../core/data/cached_loader.dart';
import '../../../core/data/providers.dart';
import '../../../core/data/user_store.dart';
import '../../../core/utils/json.dart';
import '../domain/weather.dart';

/// Thời tiết một điểm; null là "Toàn xã".
final weatherProvider = cachedFamily<WeatherReport, int?>(
  (ref, point, force) => ref
      .watch(cachedLoaderProvider)
      .load(
        '/api/thoi-tiet',
        query: point == null ? null : {'diem': '$point'},
        ttl: CachePolicy.weather,
        force: force,
        parse: (j) => WeatherReport.fromJson(j! as Json),
      ),
);

/// Nhiệt độ hiện tại của 7 điểm (so sánh các điểm).
final pointsNowProvider = cachedProvider<List<PointNow>>(
  (ref, force) => ref
      .watch(cachedLoaderProvider)
      .load(
        '/api/ban-do/thoi-tiet-diem',
        ttl: CachePolicy.weather,
        force: force,
        parse: (j) => parseList(j, PointNow.fromJson),
      ),
);

/// Điểm thời tiết đang chọn (null là Toàn xã), dùng chung cho màn Thời tiết và Trang chủ, lưu trên máy.
class SelectedPoint extends AsyncNotifier<int?> {
  static const _key = 'diem_thoi_tiet';

  UserStore get _store => ref.read(userStoreProvider);

  @override
  Future<int?> build() async {
    final settings = await _store.read(UserKey.settings);
    return settings is Map ? settings[_key] as int? : null;
  }

  Future<void> select(int? point) async {
    // Lần đầu dùng provider ngay trong select (lần mở đầu): đợi build() đọc xong, kẻo nó ghi đè điểm mới bằng giá trị cũ.
    await future.then((_) {}, onError: (_) {});
    state = AsyncData(point);
    final settings = await _store.read(UserKey.settings);
    await _store.write(UserKey.settings, {if (settings is Map) ...settings, _key: point});
  }
}

final selectedPointProvider = AsyncNotifierProvider<SelectedPoint, int?>(SelectedPoint.new);

/// Thời tiết của điểm đang chọn.
final currentWeatherProvider = Provider<AsyncValue<Cached<WeatherReport>>>((ref) {
  final point = ref.watch(selectedPointProvider);
  return switch (point) {
    AsyncData(:final value) => ref.watch(weatherProvider(value)),
    AsyncError(:final error, :final stackTrace) => AsyncError(error, stackTrace),
    _ => const AsyncLoading(),
  };
});
