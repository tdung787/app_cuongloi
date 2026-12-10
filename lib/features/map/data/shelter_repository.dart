import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_service.dart';
import '../domain/shelters.dart';
import 'map_repository.dart';

/// Khu sơ tán từ lớp đã lưu (dùng được khi mất mạng).
final sheltersProvider = FutureProvider<List<Shelter>>(
  (ref) async => Shelter.fromGeojson((await ref.watch(layerGeojsonProvider('khu-so-tan').future)).data),
);

/// Khu sơ tán gần vị trí máy nhất; null khi chưa có vị trí.
final nearestShelterProvider = FutureProvider<({Shelter shelter, double meters})?>((ref) async {
  final location = await ref.watch(userLocationProvider.future);
  if (location is! LocationFound) return null;
  return nearestShelter(await ref.watch(sheltersProvider.future), location.position);
});
