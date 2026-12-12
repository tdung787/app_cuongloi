import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../features/permissions/permission_page.dart';

enum LocationAccess {
  granted,

  /// Chưa hỏi hoặc đã từ chối một lần: còn hỏi được.
  askable,

  /// Đã từ chối hẳn: chỉ mở cài đặt máy được.
  deniedForever,

  /// Định vị của máy đang tắt.
  serviceOff,
}

typedef LatLon = ({double lat, double lon});

/// Vị trí kèm sai số (mét).
typedef GpsFix = ({double lat, double lon, double accuracy});

/// Vị trí khi đang dùng app (không xin vị trí nền). Tách lớp để test thay bằng bản giả.
class LocationService {
  const LocationService({
    this.getPosition = Geolocator.getCurrentPosition,
    this.lastKnown = Geolocator.getLastKnownPosition,
  });

  /// Geolocator, thay được trong test.
  final Future<Position> Function({LocationSettings? locationSettings}) getPosition;
  final Future<Position?> Function({bool forceAndroidLocationManager}) lastKnown;

  /// Mỗi lần thử lấy vị trí chờ tối đa chừng này.
  static const attemptLimit = Duration(seconds: 15);

  Future<LocationAccess> access() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceOff;
    return _map(await Geolocator.checkPermission());
  }

  /// Hộp thoại xin quyền của hệ điều hành. Màn hình gọi [ask], không gọi thẳng hàm này.
  Future<LocationAccess> request() async => _map(await Geolocator.requestPermission());

  /// Màn giải thích (mục 17) trước hộp thoại của hệ điều hành: [explain] trả true khi người dùng bấm
  /// "Cho phép". Đã từ chối hẳn thì màn giải thích có nút "Mở cài đặt" và mở cài đặt của app.
  Future<LocationAccess> ask(Future<bool> Function({required bool blocked}) explain) async {
    final a = await access();
    if (a != LocationAccess.askable && a != LocationAccess.deniedForever) return a;
    final blocked = a == LocationAccess.deniedForever;
    if (!await explain(blocked: blocked)) return a;
    if (!blocked) return request();
    await openSettings();
    return a;
  }

  /// Vị trí hiện tại; chờ quá lâu (máy rẻ, trong nhà) thì dùng vị trí biết gần nhất.
  Future<LatLon?> current() async {
    final f = await fix();
    return f == null ? null : (lat: f.lat, lon: f.lon);
  }

  /// Như [current], kèm sai số để ghi vào phản ánh.
  /// Độ chính xác trung bình trước (nhanh, ít pin). Hết giờ thì thử thêm một lần độ chính xác cao: có máy chỉ bật GPS
  /// khi có app xin độ chính xác cao, nên lần đầu không bao giờ có vị trí. Vẫn không được thì dùng vị trí biết gần nhất.
  Future<GpsFix?> fix() async {
    Future<Position> at(LocationAccuracy accuracy) => getPosition(
      locationSettings: LocationSettings(accuracy: accuracy, timeLimit: attemptLimit),
    );
    try {
      final p = await at(LocationAccuracy.medium)
          .catchError((Object _) => at(LocationAccuracy.high), test: (e) => e is TimeoutException);
      return (lat: p.latitude, lon: p.longitude, accuracy: p.accuracy);
    } catch (_) {
      final p = await lastKnown();
      return p == null ? null : (lat: p.latitude, lon: p.longitude, accuracy: p.accuracy);
    }
  }

  /// Theo dõi vị trí khi app đang mở: chỉ báo khi máy dời quá [watchDistance] để đỡ tốn pin.
  Stream<LatLon> watch() => Geolocator.getPositionStream(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: watchDistance),
  ).map((p) => (lat: p.latitude, lon: p.longitude));

  /// Bộ lọc khoảng cách của [watch], mét.
  static const watchDistance = 50;

  Future<void> openSettings() => Geolocator.openAppSettings();

  static LocationAccess _map(LocationPermission p) => switch (p) {
    LocationPermission.always || LocationPermission.whileInUse => LocationAccess.granted,
    LocationPermission.deniedForever => LocationAccess.deniedForever,
    _ => LocationAccess.askable,
  };
}

final locationServiceProvider = Provider((ref) => const LocationService());

/// Trạng thái vị trí của máy cho các màn đang mở.
sealed class UserLocation {
  const UserLocation();
}

class LocationNeedsAccess extends UserLocation {
  const LocationNeedsAccess(this.access);
  final LocationAccess access;
}

class LocationFound extends UserLocation {
  const LocationFound(this.position);
  final LatLon position;
}

/// Có quyền nhưng không lấy được vị trí.
class LocationUnavailable extends UserLocation {
  const LocationUnavailable();
}

class UserLocationNotifier extends AsyncNotifier<UserLocation> {
  LocationService get _service => ref.read(locationServiceProvider);

  /// Đã có quyền thì lấy vị trí ngay; chưa có thì chờ người dùng bấm (không tự bật hộp thoại).
  @override
  Future<UserLocation> build() async {
    ref.onDispose(_stopWatch);
    final access = await _service.access();
    if (access != LocationAccess.granted) return LocationNeedsAccess(access);
    return _locate();
  }

  StreamSubscription<LatLon>? _watch;
  bool _paused = false;

  /// App chạy nền: dừng theo dõi vị trí (không chạy nền, mục 19).
  void pauseWatch() {
    _paused = true;
    _stopWatch();
  }

  void _stopWatch() {
    _watch?.cancel();
    _watch = null;
  }

  /// App mở lại: theo dõi tiếp nếu đã có vị trí (tức là đã có quyền).
  void resumeWatch() {
    _paused = false;
    if (state.value is LocationFound) _startWatch();
  }

  void _startWatch() {
    if (!ref.mounted || _paused || _watch != null) return;
    _watch = _service.watch().listen(
      (p) => state = AsyncData(LocationFound(p)),
      // Thu hồi quyền hoặc tắt định vị giữa chừng: dừng, giữ vị trí cuối.
      onError: (Object _) => _stopWatch(),
    );
  }

  /// Người dùng bấm "Dùng vị trí của tôi".
  Future<void> requestAndLocate() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final prompt = ref.read(permissionPromptProvider);
      final access = await _service.ask(({required blocked}) => prompt(AppPermission.location, blocked: blocked));
      if (access != LocationAccess.granted) return LocationNeedsAccess(access);
      return _locate();
    });
  }

  Future<UserLocation> _locate() async {
    final p = await _service.current();
    if (p == null) return const LocationUnavailable();
    // Có vị trí tức là có quyền "khi dùng app": theo dõi tiếp để báo vùng nguy hiểm (mục 19).
    Future.microtask(_startWatch);
    return LocationFound(p);
  }
}

final userLocationProvider = AsyncNotifierProvider<UserLocationNotifier, UserLocation>(UserLocationNotifier.new);
