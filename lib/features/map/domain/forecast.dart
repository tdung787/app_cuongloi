import 'dart:typed_data';
import 'dart:ui' show Color;

import '../../../core/theme/tokens.dart';
import '../../../core/location/location_service.dart';
import '../../../core/utils/json.dart';

/// Kỳ của lớp dự báo: mỗi giờ, mỗi ngày hoặc mỗi tuần một tệp giá trị.
enum ForecastPeriod { gio, ngay, tuan }

/// "#38bdf8" hoặc "#38bdf8cc" (RGBA như CSS).
Color _hex(String s) {
  final h = s.replaceFirst('#', '');
  final v = int.parse(h, radix: 16);
  return h.length == 8 ? Color(((v & 0xFF) << 24) | (v >> 8)) : Color(0xFF000000 | v);
}

/// Một mức của lớp: [from] ≤ giá trị < [to]; null là không giới hạn phía đó.
class ForecastLevel {
  ForecastLevel.fromJson(Json j)
    : from = numOf(j['tu']),
      to = numOf(j['den']),
      label = core(textOf(j['nhan']), 'nhan'),
      color = Pending.gridLevel(j['nhan']! as String) ?? _hex(core(textOf(j['mau']), 'mau'));

  final double? from;
  final double? to;
  final String label;
  final Color color;

  bool contains(double v) => (from == null || v >= from!) && (to == null || v < to!);
}

/// Một lớp trong `lop[]` của `GET /api/ban-do/du-bao`. Cốt lõi: `khoa`, `ky`, `muc`, `thang` (thiếu `thang` thì mọi
/// giá trị đọc ra sai, nên bỏ lớp chứ không đoán).
class ForecastLayer {
  ForecastLayer.fromJson(Json j)
    : key = core(textOf(j['khoa']), 'khoa'),
      label = textOf(j['nhan']) ?? j['khoa']! as String,
      group = textOf(j['nhom']) ?? '',
      period = ForecastPeriod.values.byName(core(textOf(j['ky']), 'ky')),
      unit = textOf(j['don_vi']) ?? '',
      scale = core(numOf(j['thang']), 'thang'),
      levels = parseList(j['muc'], ForecastLevel.fromJson, 'muc');

  final String key;
  final String label;

  /// Nhóm của máy chủ: "Thời tiết", "Sạt lở", "Lũ", "Cảnh báo khác"…
  final String group;
  final ForecastPeriod period;
  final String unit;

  /// Tệp giá trị lưu số nguyên = giá trị thật × [scale].
  final double scale;
  final List<ForecastLevel> levels;

  /// Mức chứa [v]; dưới mức thấp nhất (ví dụ không mưa) thì null, ô đó không tô.
  ForecastLevel? levelOf(double? v) {
    if (v == null) return null;
    for (final l in levels) {
      if (l.contains(v)) return l;
    }
    return null;
  }
}

/// Một mốc thời gian có tệp giá trị: [version] đổi khi máy chủ tính lại; [max] = giá trị lớn nhất trong xã.
class ForecastFrame {
  ForecastFrame.fromJson(Json j)
    : time = DateTime.fromMillisecondsSinceEpoch(core(intOf(j['t']), 't') * 1000),
      version = textOf(j['v']) ?? '',
      max = {for (final e in (jsonOf(j['max']) ?? const {}).entries) e.key: numOf(e.value)};

  final DateTime time;
  final String version;
  final Map<String, double?> max;
}

/// `GET /api/ban-do/du-bao` (cốt lõi: `lop`): danh sách lớp lưới, các mốc thời gian và phiên bản lưới.
class ForecastIndex {
  ForecastIndex.fromJson(Json j)
    : gridVersion = textOf(jsonOf(j['luoi'])?['phien_ban']),
      layers = parseList(j['lop'], ForecastLayer.fromJson, 'lop'),
      frames = {
        for (final p in ForecastPeriod.values)
          p: parseOptionalList(jsonOf(j['thoi_diem'])?[p.name], ForecastFrame.fromJson),
      },
      now = intOf(j['bay_gio']) == null ? null : DateTime.fromMillisecondsSinceEpoch(intOf(j['bay_gio'])! * 1000);

  /// Null khi máy chủ chưa dựng lưới ("Lớp dự báo đang được chuẩn bị").
  final String? gridVersion;
  final List<ForecastLayer> layers;
  final Map<ForecastPeriod, List<ForecastFrame>> frames;

  /// Giờ của máy chủ lúc tính; mốc mặc định là mốc gần nhất không sau giờ này.
  final DateTime? now;

  ForecastLayer? layer(String? key) {
    for (final l in layers) {
      if (l.key == key) return l;
    }
    return null;
  }

  List<ForecastFrame> framesOf(ForecastLayer layer) => frames[layer.period]!;

  /// Mốc đang diễn ra lúc [time] (mốc cuối không sau [time]); trước mốc đầu thì lấy mốc đầu.
  int frameAt(ForecastLayer layer, DateTime time) {
    final list = framesOf(layer);
    var at = 0;
    for (var i = 0; i < list.length; i++) {
      if (!list[i].time.isAfter(time)) at = i;
    }
    return at;
  }

  /// Đường dẫn tệp giá trị (cùng cách đặt tên với web): giờ theo UTC `YYYYMMDDHH`, ngày và tuần theo
  /// ngày ở Việt Nam `YYYYMMDD`.
  static String valuesPath(ForecastPeriod period, ForecastFrame f) {
    String two(int n) => n.toString().padLeft(2, '0');
    final utc = f.time.toUtc();
    if (period == ForecastPeriod.gio) {
      return '/api/ban-do/du-bao/gio/${utc.year}${two(utc.month)}${two(utc.day)}${two(utc.hour)}.json';
    }
    final vn = utc.add(const Duration(hours: 7)); // Asia/Ho_Chi_Minh, không đổi giờ theo mùa
    return '/api/ban-do/du-bao/${period.name}/${vn.year}${two(vn.month)}${two(vn.day)}.json';
  }
}

/// Ô không có số liệu (ngoài vùng tính, hoặc lớp không tính cho loại đất đó).
const noValue = -0x80000000;

/// Giá trị thật của ô [cell] (đã chia [ForecastLayer.scale]); null khi ngoài lưới hoặc ô không có số liệu.
double? cellValue(Int32List values, int cell, ForecastLayer layer) =>
    cell < 0 || cell >= values.length || values[cell] == noValue ? null : values[cell] / layer.scale;

/// Đọc mảng giá trị của lớp [key] trong tệp giá trị; null thành [noValue].
Int32List? parseValues(Object? json, String key) {
  final list = jsonOf(jsonOf(json)?['lop'])?[key];
  if (list is! List) return null;
  final out = Int32List(list.length);
  for (var i = 0; i < list.length; i++) {
    out[i] = intOf(list[i]) ?? noValue;
  }
  return out;
}

/// Lưới dự báo: mỗi ô là một tứ giác gần vuông khoảng 100 m, thứ tự trùng thứ tự trong tệp giá trị.
/// Toạ độ góc lưu dạng số thực 32 bit tính từ góc tây nam ([west], [south]) để giữ độ chính xác dưới 1 m.
class ForecastGrid {
  ForecastGrid(this.west, this.south, this.corners) {
    var e = 0.0, n = 0.0;
    for (var i = 0; i < corners.length; i += 2) {
      if (corners[i] > e) e = corners[i];
      if (corners[i + 1] > n) n = corners[i + 1];
    }
    east = west + e;
    north = south + n;
  }

  /// Đọc `luoi.geojson`: mỗi ô một Polygon 4 góc (vòng khép kín 5 điểm).
  factory ForecastGrid.fromGeojson(Object? json) {
    final features = (json! as Json)['features']! as List;
    final rings = [for (final f in features) ((((f as Json)['geometry']! as Json)['coordinates']! as List)[0] as List)];
    var w = double.infinity, s = double.infinity;
    for (final r in rings) {
      for (final p in r) {
        final lon = ((p as List)[0] as num).toDouble(), lat = (p[1] as num).toDouble();
        if (lon < w) w = lon;
        if (lat < s) s = lat;
      }
    }
    final corners = Float32List(rings.length * 8);
    for (var i = 0; i < rings.length; i++) {
      for (var k = 0; k < 4; k++) {
        final p = rings[i][k] as List;
        corners[i * 8 + k * 2] = (p[0] as num).toDouble() - w;
        corners[i * 8 + k * 2 + 1] = (p[1] as num).toDouble() - s;
      }
    }
    return ForecastGrid(w, s, corners);
  }

  final double west;
  final double south;
  late final double east;
  late final double north;

  /// 8 số mỗi ô: (kinh độ, vĩ độ) của 4 góc, đã trừ [west], [south].
  final Float32List corners;

  int get length => corners.length ~/ 8;

  /// Ô chứa [p]; -1 khi ngoài lưới.
  int cellAt(LatLon p) {
    final x = p.lon - west, y = p.lat - south;
    final c = corners;
    for (var i = 0; i < length; i++) {
      final o = i * 8;
      var inside = false;
      for (var k = 0, j = 3; k < 4; j = k++) {
        final (xk, yk, xj, yj) = (c[o + k * 2], c[o + k * 2 + 1], c[o + j * 2], c[o + j * 2 + 1]);
        if ((yk > y) != (yj > y) && x < (xj - xk) * (y - yk) / (yj - yk) + xk) inside = !inside;
      }
      if (inside) return i;
    }
    return -1;
  }
}

/// Thiên tai theo thứ tự và tên ngắn của đặc tả, kèm khoá lớp lưới. Chỉ hiện những thiên tai có lớp trong
/// `/api/ban-do/du-bao` ([hazardChoices]): "Lũ quét lũ ống" (chưa có lớp dự báo, web chỉ có lớp điểm
/// `diem-lu-quet`) và "Nắng nóng" (máy chủ chưa có lớp) đang ẩn.
const hazardLayers = <({String label, String? key})>[
  (label: 'Sạt lở', key: 'sat_lo'),
  (label: 'Lũ lụt', key: 'lu'),
  (label: 'Lũ quét lũ ống', key: null),
  (label: 'Cháy rừng', key: 'chay_rung'),
  (label: 'Rét', key: 'ret'),
  (label: 'Nắng nóng', key: 'nang_nong'),
  (label: 'Hạn hán', key: 'han_han'),
];

/// Chip thiên tai trên màn Bản đồ và thẻ "Thiên tai" của bảng lớp: thiên tai có lớp trong `/api/ban-do/du-bao`,
/// theo thứ tự và tên ngắn ở [hazardLayers]; thiên tai chưa có lớp dự báo thì ẩn. Lớp thiên tai máy chủ thêm sau
/// (không thuộc nhóm "Thời tiết", không phải lớp của thẻ Đầu vào) đứng cuối, tên của máy chủ.
List<({String label, String key})> hazardChoices(ForecastIndex? index) {
  if (index == null) return const [];
  final known = {
    for (final l in [...hazardLayers, ...inputLayers]) l.key,
  };
  return [
    for (final h in hazardLayers)
      if (h.key case final key? when index.layer(key) != null) (label: h.label, key: key),
    for (final l in index.layers)
      if (!known.contains(l.key) && l.group != 'Thời tiết') (label: l.label, key: l.key),
  ];
}

/// Thẻ "Đầu vào" của bảng lớp.
const inputLayers = <({String label, String key})>[
  (label: 'Mưa', key: 'mua'),
  (label: 'Mưa 24 giờ', key: 'mua24'),
  (label: 'Nhiệt độ', key: 'nhiet_do'),
  (label: 'Độ ẩm', key: 'do_am'),
  (label: 'Gió', key: 'gio'),
  (label: 'CMI', key: 'cmi'),
];

/// Tên ngắn của lớp trên chip, thanh thời gian và chú giải; lớp lạ dùng tên máy chủ.
String layerName(ForecastLayer layer) {
  for (final l in [...hazardLayers, ...inputLayers]) {
    if (l.key == layer.key) return l.label;
  }
  return layer.label;
}
