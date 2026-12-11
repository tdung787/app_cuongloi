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

/// Lớp đối tượng bật tắt được trong thẻ Nền.
enum FeatureLayer {
  hamlets('xom', 'Ranh giới xóm'),
  landslides('diem-sat-lo', 'Điểm sạt lở'),
  floods('diem-ngap', 'Điểm ngập'),
  shelters('khu-so-tan', 'Khu sơ tán');

  const FeatureLayer(this.key, this.label);
  final String key;
  final String label;

  static FeatureLayer of(PointKind kind) => switch (kind) {
    PointKind.landslide => landslides,
    PointKind.flood => floods,
    PointKind.shelter => shelters,
  };
}

/// Vị trí xem: tâm và mức phóng.
typedef MapCamera = ({double lat, double lon, double zoom});

/// Lớp đang bật, bản đồ nền, lớp đối tượng đang tắt và vị trí xem cuối (đặc tả mục 2), lưu ở `settings.ban_do`.
class MapPrefs {
  const MapPrefs({this.layer, this.base = MapBase.road, this.hidden = const {}, this.camera});

  factory MapPrefs.fromJson(Object? j) {
    if (j is! Json) return const MapPrefs();
    final cam = j['xem'];
    return MapPrefs(
      layer: j['lop'] as String?,
      base: MapBase.values.asNameMap()[j['nen']] ?? MapBase.road,
      hidden: {
        for (final k in (j['an'] as List?) ?? const []) ?FeatureLayer.values.where((f) => f.key == k).firstOrNull,
      },
      camera: cam is List && cam.length == 3 && cam.every((v) => v is num)
          ? (lat: (cam[0] as num).toDouble(), lon: (cam[1] as num).toDouble(), zoom: (cam[2] as num).toDouble())
          : null,
    );
  }

  /// Khoá lớp lưới (`khoa` trong `/api/ban-do/du-bao`); null là chưa bật lớp nào.
  final String? layer;
  final MapBase base;
  final Set<FeatureLayer> hidden;
  final MapCamera? camera;

  bool shows(FeatureLayer f) => !hidden.contains(f);

  MapPrefs copyWith({String? Function()? layer, MapBase? base, Set<FeatureLayer>? hidden, MapCamera? camera}) =>
      MapPrefs(
        layer: layer == null ? this.layer : layer(),
        base: base ?? this.base,
        hidden: hidden ?? this.hidden,
        camera: camera ?? this.camera,
      );

  Json toJson() => {
    'lop': layer,
    'nen': base.name,
    'an': [for (final f in hidden) f.key],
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
