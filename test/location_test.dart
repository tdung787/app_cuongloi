import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';

Position _pos(double lat, double lon) => Position(
  latitude: lat,
  longitude: lon,
  timestamp: DateTime(2026, 12, 12),
  accuracy: 12,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  group('LocationService.fix', () {
    late List<LocationSettings> tries;
    late List<Object> answers; // Position hoặc lỗi, theo thứ tự lần thử

    LocationService service({Position? last}) => LocationService(
      getPosition: ({locationSettings}) async {
        tries.add(locationSettings!);
        final a = answers.removeAt(0);
        if (a is Position) return a;
        throw a;
      },
      lastKnown: ({forceAndroidLocationManager = false}) async => last,
    );

    setUp(() => tries = []);

    test('độ chính xác trung bình có vị trí: không thử lại', () async {
      answers = [_pos(22.3, 106.1)];
      expect((await service().fix())?.lat, 22.3);
      expect(tries.map((s) => s.accuracy), [LocationAccuracy.medium]);
    });

    test('hết 15 giây ở độ chính xác trung bình: thử thêm 15 giây độ chính xác cao', () async {
      answers = [TimeoutException('hết giờ'), _pos(22.33, 106.14)];
      expect((await service().fix())?.lon, 106.14);
      expect(tries.map((s) => s.accuracy), [LocationAccuracy.medium, LocationAccuracy.high]);
      expect(tries.map((s) => s.timeLimit), everyElement(const Duration(seconds: 15)));
    });

    test('cả hai lần hết giờ: dùng vị trí biết gần nhất; không có thì null', () async {
      answers = [TimeoutException('hết giờ'), TimeoutException('hết giờ')];
      expect((await service(last: _pos(22.1, 106.2)).fix())?.lat, 22.1);
      answers = [TimeoutException('hết giờ'), TimeoutException('hết giờ')];
      expect(await service().fix(), isNull);
    });

    test('lỗi khác hết giờ (mất quyền, tắt định vị): không thử lại', () async {
      answers = [const LocationServiceDisabledException()];
      expect(await service().fix(), isNull);
      expect(tries, hasLength(1));
    });
  });
}
