import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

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
  const LocationService();

  Future<LocationAccess> access() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceOff;
    return _map(await Geolocator.checkPermission());
  }

  /// Hộp thoại xin quyền của hệ điều hành.
  /// shortcut: chưa có màn giải thích trước hộp thoại (mục 17), thêm ở giai đoạn 6.
  Future<LocationAccess> request() async => _map(await Geolocator.requestPermission());

  /// Vị trí hiện tại; chờ quá lâu (máy rẻ, trong nhà) thì dùng vị trí biết gần nhất.
  Future<LatLon?> current() async {
    final f = await fix();
    return f == null ? null : (lat: f.lat, lon: f.lon);
  }

  /// Như [current], kèm sai số để ghi vào phản ánh.
  Future<GpsFix?> fix() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 15)),
      );
      return (lat: p.latitude, lon: p.longitude, accuracy: p.accuracy);
    } catch (_) {
      final p = await Geolocator.getLastKnownPosition();
      return p == null ? null : (lat: p.latitude, lon: p.longitude, accuracy: p.accuracy);
    }
  }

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
    final access = await _service.access();
    if (access != LocationAccess.granted) return LocationNeedsAccess(access);
    return _locate();
  }

  /// Người dùng bấm "Dùng vị trí của tôi".
  Future<void> requestAndLocate() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      var access = await _service.access();
      if (access == LocationAccess.askable) access = await _service.request();
      if (access == LocationAccess.deniedForever) {
        await _service.openSettings();
        return const LocationNeedsAccess(LocationAccess.deniedForever);
      }
      if (access != LocationAccess.granted) return LocationNeedsAccess(access);
      return _locate();
    });
  }

  Future<UserLocation> _locate() async {
    final p = await _service.current();
    return p == null ? const LocationUnavailable() : LocationFound(p);
  }
}

final userLocationProvider = AsyncNotifierProvider<UserLocationNotifier, UserLocation>(UserLocationNotifier.new);
