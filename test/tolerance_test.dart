// Chịu lỗi dữ liệu: bỏ lần lượt từng trường của mỗi API (và thay bằng giá trị sai kiểu). Trường không bắt buộc thì màn
// vẫn hiện; trường cốt lõi (bảng "Trường cốt lõi" của docs/api-may-chu.md) thì báo "Chưa tải được…".
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/cache/json_cache.dart';
import 'package:pcttcuongloi/core/data/cached_loader.dart';
import 'package:pcttcuongloi/core/data/sample_filter.dart';
import 'package:pcttcuongloi/core/network/json_api.dart';
import 'package:pcttcuongloi/core/theme/tokens.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/features/assistant/domain/chat.dart';
import 'package:pcttcuongloi/features/danger/domain/danger.dart';
import 'package:pcttcuongloi/features/danger/presentation/danger_alerts.dart';
import 'package:pcttcuongloi/features/danger/presentation/emergency_alert_page.dart';
import 'package:pcttcuongloi/features/home/domain/home_data.dart';
import 'package:pcttcuongloi/features/map/presentation/painted_map_canvas.dart';
import 'package:pcttcuongloi/features/reports/data/report_repository.dart';
import 'package:pcttcuongloi/features/warnings/domain/warning.dart';
import 'package:pcttcuongloi/features/weather/domain/weather.dart';

import 'support/danger_fakes.dart';
import 'support/fakes.dart';
import 'support/harness.dart';

/// Bảng "Trường cốt lõi" trong tài liệu: API → các trường.
final coreFields = {
  for (final m in RegExp(r'^\| `([^`]+)` \| (.+) \|$', multiLine: true).allMatches(
    File('docs/api-may-chu.md').readAsStringSync().split('## Trường cốt lõi').last.split('\nGhi chú:').first,
  ))
    m[1]!: {for (final f in RegExp('`([^`]+)`').allMatches(m[2]!)) f[1]!},
};

/// Đường dẫn mọi trường trong [json]: "items[].tieu_de", "tinh_hinh.cap.ngap". Bỏ khoá app tự thêm.
Set<String> fieldPaths(Object? json, [String at = '']) => switch (json) {
  final Map<String, Object?> m => {
    for (final e in m.entries)
      if (e.key != serverDateKey) ...{
        if (at.isEmpty || at.endsWith('.')) '$at${e.key}' else '$at.${e.key}',
        ...fieldPaths(e.value, at.isEmpty ? e.key : '$at.${e.key}'),
      },
  },
  final List<Object?> l => {for (final e in l) ...fieldPaths(e, '$at[]')},
  _ => const {},
};

/// Bản sao của [json] với trường [path] bị bỏ ([wrong] false) hoặc thay bằng giá trị sai kiểu, ở mọi mục của danh sách.
Object? mutate(Object? json, String path, {required bool wrong}) {
  final copy = jsonDecode(jsonEncode(json)) as Object?;
  void walk(Object? node, List<String> keys) {
    final key = keys.first;
    if (key == '[]') {
      for (final e in node is List ? node : const <Object?>[]) {
        walk(e, keys.sublist(1));
      }
    } else if (node is Map<String, Object?> && node.containsKey(key)) {
      if (keys.length > 1) {
        walk(node[key], keys.sublist(1));
      } else if (wrong) {
        node[key] = node[key] is Map ? 'sai' : {'sai': 1};
      } else {
        node.remove(key);
      }
    }
  }

  walk(copy, path.replaceAll('[]', '.[]').split('.').where((k) => k.isNotEmpty).toList());
  return copy;
}

final _failed = find.textContaining('Chưa tải được');

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(AppTabBar))).go(path);
  await tester.pumpAndSettle();
}

/// Bỏ và làm sai lần lượt từng trường của [path], mở màn bằng [open], rồi kiểm: trường thường thì [visible] vẫn có và
/// không báo lỗi; trường cốt lõi thì báo lỗi. [api] là tên trong bảng của tài liệu.
void everyField(
  String description, {
  required String api,
  required String path,
  required Future<void> Function(WidgetTester tester) open,
  required Finder Function() visible,
  TestEnv Function(Map<String, Object?> overrides)? env,
  bool coreShowsError = true,
  double height = 5000,
}) {
  testWidgets(description, (tester) async {
    phone(tester, height: height, dpr: 1);
    final body = await RecordedApi().get(path);
    final core = coreFields[api]!;
    final paths = fieldPaths(body);
    expect(paths, containsAll(core), reason: 'trường cốt lõi trong tài liệu phải có trong dữ liệu mẫu');
    final bad = <String>[];
    for (final field in paths) {
      for (final wrong in [false, true]) {
        final overrides = {path: mutate(body, field, wrong: wrong)};
        final e = env?.call(overrides) ?? TestEnv(api: RecordedApi(overrides: overrides));
        await pumpApp(tester, e, key: UniqueKey());
        await open(tester);
        final what = '$field ${wrong ? '(sai kiểu)' : '(thiếu)'}';
        for (Object? ex; (ex = tester.takeException()) != null;) {
          bad.add('$what: ${ex.toString().split('\n').first}');
        }
        if (core.contains(field)) {
          if (coreShowsError && _failed.evaluate().isEmpty) bad.add('$what: cốt lõi mà không báo lỗi');
        } else {
          if (_failed.evaluate().isNotEmpty) bad.add('$what: báo lỗi cả màn');
          if (visible().evaluate().isEmpty) bad.add('$what: không thấy nội dung');
        }
      }
    }
    expect(bad, isEmpty);
  });
}

void main() {
  setUpAll(loadFonts);

  group('Bỏ từng trường: màn vẫn hiện, trừ trường cốt lõi', () {
    everyField(
      'Trang chủ',
      api: '/api/trang-chu',
      path: '/api/trang-chu',
      open: (_) async {},
      visible: () => find.textContaining('Cấp 2'),
    );
    everyField(
      'danh sách cảnh báo',
      api: '/api/canh-bao',
      path: '/api/canh-bao',
      open: (t) async {
        await openTab(t, 'Tin');
        await t.tap(find.text('Cảnh báo').first);
        await t.pumpAndSettle();
      },
      visible: () => find.textContaining('Cấp 2'),
    );
    everyField(
      'chi tiết bản tin',
      api: '/api/canh-bao',
      path: '/api/canh-bao',
      open: (t) => go(t, '/tin-tuc/canh-bao/11'),
      visible: () => find.text('Đang hiệu lực'),
      // Bản tin không còn trong danh sách thì màn này báo "Không tìm thấy", đã kiểm ở danh sách.
      coreShowsError: false,
    );
    everyField(
      'danh sách tin',
      api: '/api/tin-tuc',
      path: '/api/tin-tuc',
      open: (t) => openTab(t, 'Tin'),
      visible: () => find.text('Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi'),
    );
    everyField(
      'chi tiết tin',
      api: '/api/tin-tuc/{slug}',
      path: '/api/tin-tuc/ban-tin-du-bao-thoi-tiet-3-ngay-toi',
      open: (t) => go(t, '/tin-tuc/ban-tin-du-bao-thoi-tiet-3-ngay-toi'),
      visible: () => find.text('Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi'),
    );
    everyField(
      'danh sách album',
      api: '/api/thu-vien-anh',
      path: '/api/thu-vien-anh',
      open: (t) => go(t, '/them/anh-video'),
      visible: () => find.textContaining('Diễn tập'),
    );
    everyField(
      'chi tiết album',
      api: '/api/thu-vien-anh/{slug}',
      path: '/api/thu-vien-anh/dien-tap-ung-pho-sat-lo-khu-vuc-4',
      open: (t) => go(t, '/them/anh-video/dien-tap-ung-pho-sat-lo-khu-vuc-4'),
      visible: () => find.textContaining('Diễn tập'),
    );
    everyField(
      'danh sách video',
      api: '/api/video',
      path: '/api/video',
      open: (t) => go(t, '/them/anh-video?tab=video'),
      visible: () => find.textContaining('YouTube'),
    );
    everyField(
      'danh mục: chọn thôn',
      api: '/api/danh-muc',
      path: '/api/danh-muc',
      open: (t) => go(t, '/them/thon'),
      visible: () => find.text('Bản Cằm'),
    );
    everyField(
      'danh mục: form phản ánh (có danh sách dự phòng, thiếu trường nào cũng gửi được)',
      api: '/api/danh-muc',
      path: '/api/danh-muc',
      open: (t) => go(t, '/them/phan-anh'),
      visible: () => find.text('Gửi phản ánh'),
      coreShowsError: false,
    );
    everyField(
      'Trang chủ: thẻ thời tiết',
      api: '/api/thoi-tiet',
      path: '/api/thoi-tiet',
      open: (_) async {},
      visible: () => find.text('15°'),
    );
    everyField(
      'Thời tiết',
      api: '/api/thoi-tiet',
      path: '/api/thoi-tiet',
      open: (t) => openTab(t, 'Thời tiết'),
      visible: () => find.text('Bây giờ · Toàn xã'),
    );
    everyField(
      'Thời tiết: so sánh các điểm',
      api: '/api/ban-do/thoi-tiet-diem',
      path: '/api/ban-do/thoi-tiet-diem',
      open: (t) => openTab(t, 'Thời tiết'),
      visible: () => find.text('Thôn Hoa Lư'),
    );
    everyField(
      'Bản đồ: danh sách lớp',
      api: '/api/ban-do/lop',
      path: '/api/ban-do/lop',
      open: (t) => openTab(t, 'Bản đồ'),
      visible: () => find.byType(PaintedMapCanvas),
      height: 720,
    );
    for (final layer in ['diem-sat-lo', 'khu-so-tan', 'ranh-gioi', 'xom']) {
      everyField(
        'Bản đồ và vùng nguy hiểm: lớp $layer',
        api: '/api/ban-do/lop/{lop}.geojson',
        path: '/api/ban-do/lop/$layer.geojson',
        env: (o) => dangerEnv(overrides: o),
        open: (t) => openTab(t, 'Bản đồ'),
        visible: () => find.byType(PaintedMapCanvas),
        height: 720,
        coreShowsError: false, // một lớp hỏng thì bỏ lớp đó, bản đồ vẫn vẽ các lớp khác
      );
    }
    everyField(
      'Bản đồ: lớp dự báo',
      api: '/api/ban-do/du-bao',
      path: '/api/ban-do/du-bao',
      open: (t) async {
        await openTab(t, 'Bản đồ');
        await t.tap(find.bySemanticsLabel('Lớp bản đồ'));
        await t.pumpAndSettle();
      },
      visible: () => find.text('Lớp bản đồ'),
      height: 720,
    );
    everyField(
      'chi tiết phản ánh',
      api: '/api/phan-anh/{ma}',
      path: '/api/phan-anh/K7P2QX9M',
      open: (t) => go(t, '/them/phan-anh-cua-toi/K7P2QX9M'),
      visible: () => find.text('Đã xử lý'),
    );

    test('gửi phản ánh: chỉ cần mã', () async {
      final api = FakeApi();
      final body = {'ma': 'K7P2QX9M', 'loai': 'sat-lo', 'trang_thai': 'moi', 'gui_luc': '2026-12-11T15:00:00+07:00'};
      for (final field in body.keys) {
        for (final wrong in [false, true]) {
          api.response = mutate(body, field, wrong: wrong);
          final sent = submitReport(api, idempotencyKey: 'k', data: const <String, String>{});
          if (coreFields['POST /api/phan-anh']!.contains(field)) {
            await expectLater(sent, throwsA(isA<ApiException>()), reason: field);
          } else {
            expect((await sent).code, 'K7P2QX9M', reason: field);
          }
        }
      }
    });

    test('trợ lý: chỉ cần câu trả lời', () {
      final body = {
        'id': 7,
        'tra_loi': 'Gọi 112.',
        'che_do': 'ai',
        'nguon': [
          {'so': 1, 'ten': 'Cẩm nang'},
        ],
        'danh_ba': [
          {'ten': 'Trực ban', 'dien_thoai': '0209'},
        ],
      };
      for (final field in fieldPaths(body)) {
        for (final wrong in [false, true]) {
          Answer read() => Answer.fromJson(mutate(body, field, wrong: wrong)! as Json, time: testNow);
          if (coreFields['POST /api/tro-ly/hoi']!.contains(field)) {
            expect(read, throwsFormatException, reason: field);
          } else {
            expect(read().text, 'Gọi 112.', reason: field);
          }
        }
      }
    });
  });

  group('Cảnh báo và màn khẩn', () {
    /// Trường của bản tin mà thiếu thì không bật được như thường: cốt lõi, và `loai` (không biết ghép với loại điểm
    /// nào; cấp 3 thì hộp báo thay cho màn khẩn, xem danger_test.dart).
    final needed = {'id', 'cap', 'trang_thai', 'loai'};

    for (final (cap, widget) in [(3, EmergencyAlertPage), (2, WarningAlertDialog)]) {
      testWidgets('bản tin cấp $cap bỏ từng trường không bắt buộc: $widget vẫn bật', (tester) async {
        phone(tester, scale: 1);
        final body = warningJson(id: 30, cap: cap);
        for (final field in body.keys.where((k) => !needed.contains(k))) {
          for (final wrong in [false, true]) {
            final env = dangerEnv(
              overrides: {
                '/api/canh-bao': {
                  'items': [mutate(body, field, wrong: wrong)],
                },
              },
            );
            await pumpApp(tester, env, key: UniqueKey());
            expect(tester.takeException(), isNull, reason: field);
            expect(find.byType(widget), findsOneWidget, reason: '$field, sai kiểu: $wrong');
            // Không bịa phần bị thiếu.
            Finder text(String s) => find.descendant(of: find.byType(widget), matching: find.textContaining(s));
            if (field.startsWith('hieu_luc')) expect(text('hông giới hạn'), findsNothing);
            if (field == 'khu_vuc') expect(text('Toàn xã'), findsNothing);
          }
        }
      });
    }

    testWidgets('lớp điểm, xóm, ranh giới, điểm đo bỏ từng thuộc tính: màn khẩn vẫn bật', (tester) async {
      phone(tester);
      for (final path in [
        '/api/ban-do/lop/diem-sat-lo.geojson',
        '/api/ban-do/lop/xom.geojson',
        '/api/ban-do/lop/ranh-gioi.geojson',
        '/api/ban-do/lop/khu-so-tan.geojson',
        '/api/ban-do/thoi-tiet-diem',
        '/api/ban-do/lop',
      ]) {
        final body = await RecordedApi().get(path);
        final core = coreFields[path.endsWith('.geojson') ? '/api/ban-do/lop/{lop}.geojson' : path]!;
        for (final field in fieldPaths(body)) {
          if (core.contains(field) || field.endsWith('.muc_do_nguy_co')) continue;
          // Mất hẳn thuộc tính của điểm là mất luôn mức nguy cơ.
          if (path.endsWith('diem-sat-lo.geojson') && field == 'features[].properties') continue;
          await pumpApp(
            tester,
            dangerEnv(overrides: {...level3(), path: mutate(body, field, wrong: true)}),
            key: UniqueKey(),
          );
          expect(tester.takeException(), isNull, reason: '$path $field');
          expect(find.byType(EmergencyAlertPage), findsOneWidget, reason: '$path $field');
        }
      }
    });

    Json broken(Json j) => {...j}..remove('cap');

    test('bản tin hỏng bị bỏ riêng; bản có thể đang hiệu lực bị bỏ mà không còn bản nào khác thì báo lỗi', () {
      final ok = warningJson(id: 2);
      final ended = warningJson(id: 3, status: 'het_hieu_luc');
      List<int> ids(List<Object?> l) => [for (final w in parseWarnings(l, 'items')) w.id];
      expect(ids([broken(warningJson()), ok, ended]), [2, 3]);
      expect(ids([broken(ended), warningJson(id: 4, status: 'da_thu_hoi')]), [4]);
      expect(() => ids([broken(warningJson()), ended]), throwsFormatException); // không được trông như bình yên
      expect(() => ids([warningJson(status: 'ma_la'), ended]), throwsFormatException);
      expect(ids([]), isEmpty);
    });

    test('thiếu khu_vuc: không hiện khu vực, vẫn báo như toàn xã (trong xã)', () {
      for (final v in [
        {...warningJson()}..remove('khu_vuc'),
        {...warningJson(), 'khu_vuc': 'Vũ Loan'},
        {
          ...warningJson(),
          'khu_vuc': ['Thôn Bản Pìn', 7],
        },
      ]) {
        final w = Warning.fromJson(v);
        expect(w.areaText, isNull);
        expect(warningCovers(w, myArea), isTrue);
        expect(warningCovers(w, null), isFalse);
      }
      expect(warning(areas: []).areaText, 'Toàn xã');
    });

    test('tình hình: thiếu một cấp mà cấp kia là 0 thì không ghi "Bình thường"', () {
      TodaySituation s(Json cap) => TodaySituation.fromJson({'cap': cap}, updatedAt: null);
      expect(s({'sat_lo': 0}).headline, isNull);
      expect(s({'sat_lo': 2}).headline, '${CapLevel.c2.name}: sạt lở');
      expect(s({'sat_lo': 0, 'ngap': 0}).headline, startsWith('Bình thường'));
    });
  });

  group('Thời tiết', () {
    Json body() => jsonDecode(File('test/data/thoi_tiet.json').readAsStringSync()) as Json;

    test('không có hien_tai thì lấy giờ đo cuối trong gio; không có cả hai thì lỗi', () {
      final full = WeatherReport.fromJson(body());
      final w = WeatherReport.fromJson(body()..['hien_tai'] = null);
      expect((w.current.time, w.nowIndex), (full.current.time, full.nowIndex));
      expect(() => WeatherReport.fromJson(body()..addAll({'hien_tai': null, 'gio': null})), throwsFormatException);
    });

    test('một giờ thiếu lượng mưa: tổng mưa là null, không cộng thiếu', () {
      final j = body();
      ((j['gio']! as List)[30] as Json).remove('luong_mua');
      final w = WeatherReport.fromJson(j);
      expect(w.rainNext24h, isNull);
      expect(w.rainPast24h, isNotNull);
    });
  });

  group('Lưới chặn dữ liệu mẫu', () {
    final article = {
      'slug': 'a',
      'tieu_de': '[MẪU] Bài thử',
      'doan_van': ['x'],
    };
    Map<String, Object?> item(String title) => {'slug': title, 'tieu_de': title, 'youtube_id': 'x'};
    final dropped = ['[MẪU] Một', 'Hai [MẪU]', '[THỬ NGHIỆM] Ba', 'THỬ NGHIỆM – không phải cảnh báo thật'];
    // So tên có phân biệt hoa thường.
    final kept = ['Trồng thử nghiệm giống lúa mới', 'Thử nghiệm còi báo', '[mẫu] viết thường', 'Nhà mẫu'];
    final titles = [...dropped, ...kept];
    final samples = <String, Object?>{
      '/api/tin-tuc': {'items': titles.map(item).toList()},
      '/api/thu-vien-anh': {'items': titles.map(item).toList()},
      '/api/video': {'items': titles.map(item).toList()},
      '/api/canh-bao': {
        'items': [
          for (final (i, t) in titles.indexed) {...warningJson(id: i, cap: 3), 'tieu_de': t},
        ],
      },
      '/api/trang-chu': {
        'canh_bao': [
          for (final (i, t) in titles.indexed) {...warningJson(id: i, cap: 3), 'tieu_de': t},
        ],
      },
      '/api/danh-muc': {'thon': titles},
      '/api/thoi-tiet': {
        'diem': [
          for (final t in titles) {'id': 1, 'ten': t},
        ],
      },
      '/api/ban-do/thoi-tiet-diem': [
        for (final t in titles) {'ten': t},
      ],
      '/api/ban-do/lop/xom.geojson': {
        'features': [
          for (final t in titles)
            {
              'geometry': null,
              'properties': {'ten': t},
            },
        ],
      },
    };

    for (final drop in [true, false]) {
      test(drop ? 'bản thật: bỏ mục mẫu trước khi đọc và trước khi lưu' : 'bản thử: giữ nguyên', () async {
        for (final MapEntry(key: path, value: body) in samples.entries) {
          final api = FakeApi()..response = body;
          final cache = MemoryCache();
          final loader = CachedLoader(api: api, cache: cache, dropSamples: drop);
          Object? seen;
          await loader.load(path, ttl: const Duration(minutes: 1), parse: (j) => seen = j).drain<void>();
          for (final json in [seen, cache.entries[path]!.body]) {
            final text = jsonEncode(json);
            for (final t in kept) {
              expect(text, contains(t), reason: path);
            }
            for (final t in dropped) {
              expect(text.contains(t), !drop, reason: '$path: $t');
            }
          }
          // Bản đã lưu từ trước khi có lưới chặn cũng được lọc lúc đọc.
          cache.entries[path] = CacheEntry(body, DateTime.now(), null);
          await loader.load(path, ttl: const Duration(minutes: 1), parse: (j) => seen = j).drain<void>();
          expect(jsonEncode(seen).contains(titles.first), !drop, reason: '$path (đã lưu)');
        }
      });

      test('chi tiết tin mẫu: ${drop ? 'bản thật coi như không có' : 'bản thử vẫn mở'}', () async {
        final cache = MemoryCache();
        final loader = CachedLoader(api: FakeApi()..response = article, cache: cache, dropSamples: drop);
        final load = loader.load('/api/tin-tuc/a', ttl: const Duration(minutes: 1), parse: (j) => j).drain<void>();
        if (drop) {
          await expectLater(load, throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.notFound)));
          expect(cache.entries, isEmpty);
        } else {
          await load;
          expect(cache.entries, isNotEmpty);
        }
      });

      testWidgets('bản tin mẫu cấp 3 cạnh máy: ${drop ? 'bản thật không bật màn khẩn' : 'bản thử vẫn bật'}', (
        tester,
      ) async {
        phone(tester);
        final env = dangerEnv(
          overrides: {
            '/api/canh-bao': {
              'items': [
                {...warningJson(id: 30, cap: 3), 'tieu_de': '[MẪU] Cảnh báo sạt lở đất cấp 3'},
              ],
            },
          },
        )..demo = !drop;
        await pumpApp(tester, env);
        expect(find.byType(EmergencyAlertPage), drop ? findsNothing : findsOneWidget);
        expect(env.alarm.starts, drop ? isEmpty : isNotEmpty);
      });
    }

    test('có la_du_lieu_mau thì theo trường này, không so tên; sai kiểu thì so tên', () {
      Json f(Object? flag, String name) => {'tieu_de': name, 'la_du_lieu_mau': flag};
      final body = {
        'items': [f(true, 'Một'), f(false, '[MẪU] Hai'), f('true', 'Ba'), f(null, '[MẪU] Bốn')],
      };
      expect(
        [for (final i in (dropSamples('/api/tin-tuc', body)! as Json)['items']! as List) (i as Json)['tieu_de']],
        ['[MẪU] Hai', 'Ba'],
      );
      expect(dropSamples('/api/tin-tuc/mot', f(true, 'Một')), isNull);
      final xom = {
        'features': [
          {'geometry': null, 'properties': f(true, 'Xóm')},
        ],
      };
      expect((dropSamples('/api/ban-do/lop/xom.geojson', xom)! as Json)['features'], isEmpty);
    });

    test('khu_vuc của bản tin thật giữ nguyên: bỏ tên thôn mẫu sẽ thành bản tin toàn xã', () async {
      final body = {
        'items': [
          warningJson(areas: ['[MẪU] Xóm Mẫu']),
        ],
      };
      final loader = CachedLoader(api: FakeApi()..response = body, cache: MemoryCache(), dropSamples: true);
      final c = await loader
          .load('/api/canh-bao', store: false, parse: (j) => parseWarnings((j! as Json)['items'], 'items'))
          .last;
      expect(c.data.single.wholeCommune, isFalse);
    });
  });
}
