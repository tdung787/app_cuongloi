import 'dart:ui' show Color;

import '../../../core/utils/json.dart';

/// Một nhóm màu của kiểu vẽ theo giá trị (`style.classes`).
typedef StyleClass = ({Object? value, String label, Color color});

/// Kiểu vẽ của web (`style` trong `/api/ban-do/lop`). App vẽ các lớp đã biết theo token của đặc tả; lớp máy chủ
/// mới thêm vẽ theo kiểu này.
class LayerStyle {
  LayerStyle.fromJson(Json j)
    : geometry = j['geometry'] as String? ?? 'polygon',
      field = j['field'] as String?,
      shape = j['shape'] as String?,
      color = parseCssColor(j['color']),
      fill = parseCssColor(j['fill']),
      width = (j['width'] as num?)?.toDouble() ?? 1.5,
      opacity = (j['opacity'] as num?)?.toDouble(),
      dashed = j['dash'] is List,
      classes = [
        for (final c in ((j['classes'] as List?) ?? const []).whereType<Json>())
          if (parseCssColor(c['color']) case final color?)
            (value: c['value'], label: c['label']?.toString() ?? '', color: color),
      ];

  /// polygon, line, point hoặc dot (chấm nhỏ, như nhà dân cư).
  final String geometry;

  /// Thuộc tính quyết định màu khi vẽ theo giá trị ([classes] khác rỗng).
  final String? field;

  /// Hình ghim của lớp điểm: circle, triangle, diamond, square…
  final String? shape;
  final Color? color;
  final Color? fill;
  final double width;
  final double? opacity;
  final bool dashed;
  final List<StyleClass> classes;

  /// Màu của một đối tượng theo giá trị thuộc tính [field]; không khớp nhóm nào thì màu chung hoặc nhóm đầu.
  Color colorOf(Json? props) {
    if (classes.isNotEmpty && field != null) {
      final v = props?[field];
      for (final c in classes) {
        if (c.value == v || (c.value != null && v != null && c.value.toString() == v.toString())) return c.color;
      }
    }
    return color ?? (classes.isEmpty ? const Color(0xFF64748B) : classes.first.color);
  }

  /// Màu tô vùng: `fill` của máy chủ; vẽ theo giá trị thì màu nhóm với độ đục `opacity` (web mặc định 0,6).
  Color? fillOf(Json? props) {
    if (fill != null) return fill!.a == 0 ? null : fill;
    if (classes.isEmpty) return null;
    return colorOf(props).withValues(alpha: opacity ?? 0.6);
  }
}

/// Màu CSS của máy chủ: `#rrggbb` hoặc `rgba(r,g,b,a)`; dạng khác thì null.
Color? parseCssColor(Object? v) {
  if (v is! String) return null;
  final s = v.trim();
  final hex = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(s);
  if (hex != null) return Color(0xFF000000 | int.parse(hex[1]!, radix: 16));
  final rgba = RegExp(r'^rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(?:,\s*([\d.]+)\s*)?\)$').firstMatch(s);
  if (rgba == null) return null;
  final a = double.tryParse(rgba[4] ?? '1') ?? 1;
  return Color.fromARGB((a * 255).round(), int.parse(rgba[1]!), int.parse(rgba[2]!), int.parse(rgba[3]!));
}

class MapLayer {
  MapLayer.fromJson(Json j)
    : key = j['key']! as String,
      label = j['label']! as String,
      group = j['group'] as String? ?? '',
      format = j['format']! as String,
      version = j['version']! as String,
      count = (j['count']! as num).toInt(),
      visible = j['visible'] as bool? ?? false,
      fields = {
        if (j['fields'] case final Map<String, Object?> f)
          for (final e in f.entries) e.key: e.value?.toString() ?? e.key,
      },
      labelField = j['label_field'] as String?,
      style = LayerStyle.fromJson(j['style'] as Json? ?? const {});

  final String key;
  final String label;

  /// Nhóm trên web ("Hành chính", "Điểm nguy cơ", "Ứng phó"…).
  final String group;

  /// geojson hoặc mvt.
  final String format;
  final String version;

  /// Số đối tượng.
  final int count;

  /// Bật mặc định trên web.
  final bool visible;

  /// Thuộc tính → nhãn hiển thị trong thẻ thông tin (đúng thứ tự của máy chủ).
  final Map<String, String> fields;

  /// Thuộc tính dùng làm tên đối tượng.
  final String? labelField;
  final LayerStyle style;

  /// Lớp chưa có đối tượng nào (như web: không bật được).
  bool get empty => count == 0;
}

/// `GET /api/ban-do/lop`.
class MapIndex {
  MapIndex.fromJson(Json j)
    : extent = [for (final v in j['extent']! as List) (v as num).toDouble()],
      layers = parseList(j['layers'], MapLayer.fromJson);

  /// [tây, nam, đông, bắc].
  final List<double> extent;
  final List<MapLayer> layers;

  /// Lớp geojson (tải cả lớp một lần), theo thứ tự của máy chủ. Lớp mvt (cắt ô) app chưa vẽ.
  Iterable<MapLayer> get geojsonLayers => layers.where((l) => l.format == 'geojson');

  MapLayer? layer(String key) {
    for (final l in layers) {
      if (l.key == key) return l;
    }
    return null;
  }

  String? versionOf(String key) => layer(key)?.version;
}
