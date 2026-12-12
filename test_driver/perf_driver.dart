// Driver cho integration_test/perf_test.dart: ghi tóm tắt thời gian khung hình của từng thao tác.
//   flutter drive --profile --driver=test_driver/perf_driver.dart --target=integration_test/perf_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    final out = Directory(Platform.environment['PERF_OUT'] ?? 'build/perf')..createSync(recursive: true);
    final rows = <String, Object?>{};
    for (final e in (data ?? const {}).entries) {
      final summary = TimelineSummary.summarize(Timeline.fromJson((e.value as Map).cast()));
      await summary.writeTimelineToFile(e.key, destinationDirectory: out.path, pretty: true);
      final j = summary.summaryJson;
      final build = (j['frame_build_times'] as List).cast<num>();
      final raster = (j['frame_rasterizer_times'] as List).cast<num>();
      final n = build.length < raster.length ? build.length : raster.length;
      var over = 0;
      for (var i = 0; i < n; i++) {
        if (build[i] > 16000 || raster[i] > 16000) over++;
      }
      rows[e.key] = {
        'so_khung_hinh': j['frame_count'],
        'vuot_16ms_build_hoac_raster': over,
        'vuot_16ms_build': j['missed_frame_build_budget_count'],
        'vuot_16ms_raster': j['missed_frame_rasterizer_budget_count'],
        'build_tb_ms': j['average_frame_build_time_millis'],
        'build_p90_ms': j['90th_percentile_frame_build_time_millis'],
        'build_cham_nhat_ms': j['worst_frame_build_time_millis'],
        'raster_tb_ms': j['average_frame_rasterizer_time_millis'],
        'raster_p90_ms': j['90th_percentile_frame_rasterizer_time_millis'],
        'raster_cham_nhat_ms': j['worst_frame_rasterizer_time_millis'],
      };
    }
    File('${out.path}/tom_tat.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert(rows));
  },
);
