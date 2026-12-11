import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Âm báo và rung của cảnh báo vùng nguy hiểm, làm bằng mã native (MainActivity, AppDelegate), không cần thêm thư viện.
class Alarm {
  const Alarm();

  static const _channel = MethodChannel('pcttcuongloi/bao-dong');

  /// [loop]: âm báo động lặp kèm rung lặp (màn khẩn); không thì một tiếng báo và một lần rung (báo cấp 2).
  Future<void> start({required bool loop}) => _call('start', {'lap': loop});

  Future<void> stop() => _call('stop');

  // Máy không phát được âm báo thì vẫn hiện cảnh báo trên màn hình.
  Future<void> _call(String method, [Object? args]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
  }
}

final alarmProvider = Provider<Alarm>((ref) => const Alarm());
