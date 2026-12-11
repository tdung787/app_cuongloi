import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:pcttcuongloi/features/catalog/domain/hamlet_area.dart';

// Dự báo lưới giả cho test: lưới thô khoảng 400 m (1.155 ô thay cho 11.082 ô thật, tệp thật nặng 2,7 MB)
// và giá trị tạo từ vài "vùng nguy cơ" quanh điểm sạt lở thật, đổi dần theo giờ để thấy thanh thời gian chạy.

const _step = 0.004;
const _w = 106.113584, _s = 22.248206, _e = 106.246215, _n = 22.386972;

int get _cols => ((_e - _w) / _step).ceil();
int get _rows => ((_n - _s) / _step).ceil();

/// `luoi.geojson` giả: ô vuông đều trên khung cả xã.
Map<String, Object?> fakeGrid() => {
  'type': 'FeatureCollection',
  'features': [
    for (var r = 0; r < _rows; r++)
      for (var c = 0; c < _cols; c++)
        {
          'type': 'Feature',
          'properties': {'h': r, 'c': c},
          'geometry': {
            'type': 'Polygon',
            'coordinates': [
              [
                [_w + c * _step, _s + r * _step],
                [_w + c * _step, _s + (r + 1) * _step],
                [_w + (c + 1) * _step, _s + (r + 1) * _step],
                [_w + (c + 1) * _step, _s + r * _step],
                [_w + c * _step, _s + r * _step],
              ],
            ],
          },
        },
  ],
};

/// Giá trị thấp (ngoài vùng) và cao (giữa vùng) của từng lớp, theo đơn vị thật.
const _range = <String, (double, double)>{
  'sat_lo': (2, 8.2),
  'lu': (1.5, 7.2),
  'chay_rung': (3, 7.8),
  'ret': (17, 12.5),
  'nang_nong': (33, 39.5),
  'han_han': (2.5, 7.4),
  'mua': (0, 12),
  'mua24': (0, 140),
  'nhiet_do': (16, 31),
  'do_am': (60, 96),
  'gio': (8, 70),
  'cmi': (0.7, -0.8),
};

final _index = jsonDecode(File('test/data/du-bao.json').readAsStringSync()) as Map<String, Object?>;
final _border = jsonDecode(File('test/data/ranh-gioi.geojson').readAsStringSync()) as Map<String, Object?>;
final _centers = () {
  final pts = (jsonDecode(File('test/data/diem-sat-lo.geojson').readAsStringSync()) as Map)['features'] as List;
  return [
    for (final i in [3, 40, 90]) ((pts[i] as Map)['geometry'] as Map)['coordinates'] as List,
  ];
}();

/// Tệp giá trị giả của mốc có tên [name] (`2026121007` hoặc `20261210`) cho các lớp của kỳ [period].
Map<String, Object?> fakeValues(String period, String name) {
  final phase = int.parse(name.substring(name.length - 2)) / 24 * 2 * math.pi;
  final layers = [
    for (final l in (_index['lop']! as List).cast<Map<String, Object?>>())
      if (l['ky'] == period) l,
  ];
  final out = <String, List<int?>>{for (final l in layers) l['khoa']! as String: []};
  for (var r = 0; r < _rows; r++) {
    for (var c = 0; c < _cols; c++) {
      final lon = _w + (c + 0.5) * _step, lat = _s + (r + 0.5) * _step;
      final inside = hamletIdAt(_border, (lat: lat, lon: lon)) != null;
      var heat = 0.0;
      for (final (i, p) in _centers.indexed) {
        final d2 = math.pow(lon - (p[0] as num), 2) + math.pow(lat - (p[1] as num), 2);
        final sway = 0.75 + 0.25 * math.sin(phase + i * 2);
        heat = math.max(heat, sway * math.exp(-d2 / (2 * 0.011 * 0.011)));
      }
      for (final l in layers) {
        final key = l['khoa']! as String;
        final (lo, hi) = _range[key] ?? (0, 1);
        out[key]!.add(inside ? ((lo + (hi - lo) * heat) * (l['thang']! as num)).round() : null);
      }
    }
  }
  return {'t': 0, 'luoi': (_index['luoi']! as Map)['phien_ban'], 'lop': out};
}
