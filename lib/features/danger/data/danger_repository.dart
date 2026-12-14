import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers.dart';
import '../../../core/data/user_store.dart';
import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/areas.dart';
import '../../map/data/map_repository.dart';
import '../../map/domain/map_point.dart';
import '../../warnings/data/warning_repository.dart';
import '../domain/alert_limiter.dart';
import '../domain/danger.dart';

/// Thôn chứa vị trí máy; null khi chưa có vị trí hoặc ở ngoài xã.
final locationAreaProvider = Provider<String?>((ref) {
  final location = ref.watch(userLocationProvider).value;
  if (location is! LocationFound) return null;
  return areaAt(
    location.position,
    hamlets: ref.watch(layerGeojsonProvider('xom')).value?.data,
    border: ref.watch(layerGeojsonProvider('ranh-gioi')).value?.data,
    points: ref.watch(areaPointsProvider).value ?? const [],
  );
});

/// Khoá các điểm ngập đang có bản tin ngập cấp 3 ([pointWarning]): bản đồ vẽ vòng quanh những điểm này.
final severeFloodPointsProvider = Provider<Set<String>>((ref) {
  final warnings = ref.watch(activeWarningsProvider);
  final area = ref.watch(locationAreaProvider);
  final areas = ref.watch(pointHamletsProvider);
  return {
    for (final p in ref.watch(mapPointsProvider).value ?? const <MapPoint>[])
      if (p.kind == PointKind.flood &&
          pointWarning(p, warnings, level: CapLevel.c3, area: area, pointArea: areas[p.key]) != null)
        p.key,
  };
});

/// Vùng nguy hiểm tại vị trí máy. Null khi chưa có vị trí (chưa có quyền "khi dùng app" hoặc chưa định vị được).
/// Vị trí đi qua [userLocationProvider], được theo dõi khi app đang mở và dừng khi app chạy nền.
final dangerProvider = Provider<DangerState?>((ref) {
  final location = ref.watch(userLocationProvider).value;
  if (location is! LocationFound) return null;
  final points = ref.watch(mapPointsProvider);
  final xom = ref.watch(layerGeojsonProvider('xom'));
  final border = ref.watch(layerGeojsonProvider('ranh-gioi'));
  final areaPoints = ref.watch(areaPointsProvider);
  // Chờ dữ liệu tải xong (hoặc lỗi): đánh giá khi mới có một phần thì có thể báo cấp 2 rồi mới bật màn khẩn.
  final inputs = [points, xom, border, areaPoints, ref.watch(warningsProvider)];
  if (inputs.any((a) => !a.hasValue && !a.hasError)) return null;
  return assessDanger(
    me: location.position,
    points: points.value ?? const [],
    warnings: ref.watch(activeWarningsProvider),
    area: ref.watch(locationAreaProvider),
    pointAreas: ref.watch(pointHamletsProvider),
  );
});

/// Giới hạn 6 giờ của màn khẩn theo điểm, nhớ qua các lần mở app.
final alertLimiterProvider = FutureProvider<AlertLimiter>((ref) async {
  final saved = await ref.read(userStoreProvider).read(UserKey.dangerAlerts);
  return AlertLimiter(saved: saved is Map ? saved.cast<String, Object?>() : const {}, wallNow: ref.read(clockProvider));
});

/// Id bản tin đã bật hộp báo trên máy này (dữ liệu người dùng, không hết hạn như bộ nhớ đệm).
final warnedWarningsProvider = FutureProvider<Set<int>>((ref) async {
  final saved = await ref.read(userStoreProvider).read(UserKey.warnedWarnings);
  return {...?(saved as List?)?.whereType<int>()};
});
