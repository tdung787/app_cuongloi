import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers.dart';
import '../../../core/data/user_store.dart';
import '../../../core/utils/json.dart';
import '../domain/map_point.dart';

/// Bản đồ nền trong thẻ Nền của bảng lớp.
enum MapBase {
  road('Đường'),
  satellite('Vệ tinh'),
  terrain('Địa hình');

  const MapBase(this.label);
  final String label;
}

/// Lớp geojson bật sẵn khi chưa tải được danh sách lớp của máy chủ (lần đầu mở app lúc mất mạng); có danh sách
/// thì theo `visible` của từng lớp.
const defaultVisibleLayers = {'ranh-gioi', 'xom', 'diem-sat-lo', 'diem-lu-quet', 'diem-ngap', 'khu-so-tan'};

/// Vị trí xem: tâm và mức phóng.
typedef MapCamera = ({double lat, double lon, double zoom});

/// Lớp lưới đang bật, bản đồ nền, lớp đối tượng người dùng đã bật tắt và vị trí xem cuối (đặc tả mục 2),
/// lưu ở `settings.ban_do`.
class MapPrefs {
  const MapPrefs({this.layer, this.base = MapBase.road, this.layers = const {}, this.camera});

  factory MapPrefs.fromJson(Object? j) {
    if (j is! Json) return const MapPrefs();
    final cam = j['xem'];
    return MapPrefs(
      layer: j['lop'] as String?,
      base: MapBase.values.asNameMap()[j['nen']] ?? MapBase.road,
      layers: {
        for (final k in ((j['bat'] as List?) ?? const []).whereType<String>()) k: true,
        for (final k in ((j['an'] as List?) ?? const []).whereType<String>()) k: false,
      },
      camera: cam is List && cam.length == 3 && cam.every((v) => v is num)
          ? (lat: (cam[0] as num).toDouble(), lon: (cam[1] as num).toDouble(), zoom: (cam[2] as num).toDouble())
          : null,
    );
  }

  /// Khoá lớp lưới (`khoa` trong `/api/ban-do/du-bao`); null là chưa bật lớp nào.
  final String? layer;
  final MapBase base;

  /// Lớp đối tượng (khoá `/api/ban-do/lop`) người dùng đã bật (true) hoặc tắt (false); lớp không có ở đây theo
  /// mặc định của máy chủ.
  final Map<String, bool> layers;
  final MapCamera? camera;

  /// Lớp [key] đang hiện không; [defaultOn]: `visible` của máy chủ.
  bool shows(String key, {required bool defaultOn}) => layers[key] ?? defaultOn;

  /// Bật hoặc tắt lớp [key].
  MapPrefs withLayer(String key, bool on) => copyWith(layers: {...layers, key: on});

  MapPrefs copyWith({String? Function()? layer, MapBase? base, Map<String, bool>? layers, MapCamera? camera}) =>
      MapPrefs(
        layer: layer == null ? this.layer : layer(),
        base: base ?? this.base,
        layers: layers ?? this.layers,
        camera: camera ?? this.camera,
      );

  Json toJson() => {
    'lop': layer,
    'nen': base.name,
    'bat': [
      for (final e in layers.entries)
        if (e.value) e.key,
    ],
    'an': [
      for (final e in layers.entries)
        if (!e.value) e.key,
    ],
    if (camera case final c?) 'xem': [c.lat, c.lon, c.zoom],
  };
}

class MapPrefsNotifier extends AsyncNotifier<MapPrefs> {
  static const _key = 'ban_do';

  UserStore get _store => ref.read(userStoreProvider);

  @override
  Future<MapPrefs> build() async {
    final s = await _store.read(UserKey.settings);
    return MapPrefs.fromJson(s is Map ? s[_key] : null);
  }

  Future<void> change(MapPrefs Function(MapPrefs p) edit) async {
    final next = edit(await future); // chờ bản đọc từ máy xong, không thì bản đọc về sau ghi đè thay đổi này
    state = AsyncData(next);
    final s = await _store.read(UserKey.settings);
    await _store.write(UserKey.settings, {if (s is Map) ...s, _key: next.toJson()});
  }
}

final mapPrefsProvider = AsyncNotifierProvider<MapPrefsNotifier, MapPrefs>(MapPrefsNotifier.new);

/// Máy có khoá Google Maps không (khoá nằm trong local.properties / Secrets.xcconfig lúc build).
/// Hỏi phần native trước khi tạo bản đồ: iOS thiếu khoá sẽ dừng app, Android hiện bản đồ trắng.
final mapsKeyProvider = FutureProvider<bool>((ref) async {
  try {
    return await const MethodChannel('pcttcuongloi/config').invokeMethod<bool>('hasMapsKey') ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
});

/// Yêu cầu bay tới một kết quả tìm kiếm. Ô tìm nằm trên thanh tiêu đề (ngoài màn Bản đồ) nên gửi qua đây.
class MapFocusNotifier extends Notifier<MapSearchHit?> {
  @override
  MapSearchHit? build() => null;

  void set(MapSearchHit? hit) => state = hit;
}

final mapFocusProvider = NotifierProvider<MapFocusNotifier, MapSearchHit?>(MapFocusNotifier.new);
