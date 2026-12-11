import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers.dart';
import '../../../core/data/user_store.dart';
import '../../../core/location/location_service.dart';
import '../../catalog/domain/hamlet_area.dart';
import '../../map/data/map_repository.dart';
import '../../warnings/data/warning_repository.dart';
import '../domain/alert_limiter.dart';
import '../domain/danger.dart';

/// Vùng nguy hiểm tại vị trí máy. Null khi chưa có vị trí (chưa có quyền "khi dùng app" hoặc chưa định vị được).
/// Vị trí đi qua [userLocationProvider], được theo dõi khi app đang mở và dừng khi app chạy nền.
final dangerProvider = Provider<DangerState?>((ref) {
  final location = ref.watch(userLocationProvider).value;
  if (location is! LocationFound) return null;
  final points = ref.watch(mapPointsProvider);
  final xom = ref.watch(layerGeojsonProvider('xom'));
  // Chờ điểm, xóm và bản tin tải xong (hoặc lỗi): đánh giá khi mới có một phần thì có thể báo cấp 2 rồi mới bật màn khẩn.
  if ([points, xom, ref.watch(warningsProvider)].any((a) => !a.hasValue && !a.hasError)) return null;
  final areas = xom.value?.data;
  return assessDanger(
    me: location.position,
    points: points.value ?? const [],
    warnings: ref.watch(activeWarningsProvider),
    hamletId: areas == null ? null : hamletIdAt(areas, location.position),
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
