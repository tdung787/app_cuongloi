import '../../../core/utils/json.dart';

class MapLayer {
  MapLayer.fromJson(Json j)
    : key = j['key']! as String,
      label = j['label']! as String,
      group = j['group']! as String,
      format = j['format']! as String,
      version = j['version']! as String,
      count = j['count']! as int,
      visible = j['visible'] as bool? ?? false,
      style = j['style']! as Json;

  final String key;
  final String label;
  final String group;

  /// geojson hoặc mvt.
  final String format;
  final String version;
  final int count;
  final bool visible;

  /// Kiểu vẽ của web (màu, nét). App vẽ theo token trong đặc tả nên chưa đọc trường này.
  final Json style;
}

/// `GET /api/ban-do/lop`.
class MapIndex {
  MapIndex.fromJson(Json j)
    : extent = [for (final v in j['extent']! as List) (v as num).toDouble()],
      layers = parseList(j['layers'], MapLayer.fromJson);

  /// [tây, nam, đông, bắc].
  final List<double> extent;
  final List<MapLayer> layers;

  String? versionOf(String key) {
    for (final l in layers) {
      if (l.key == key) return l.version;
    }
    return null;
  }
}
