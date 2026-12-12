import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/theme/tokens.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/core/utils/text.dart';
import 'package:pcttcuongloi/features/catalog/domain/areas.dart';
import 'package:pcttcuongloi/features/danger/domain/alert_limiter.dart';
import 'package:pcttcuongloi/features/danger/domain/danger.dart';
import 'package:pcttcuongloi/features/danger/presentation/danger_alerts.dart';
import 'package:pcttcuongloi/features/danger/presentation/emergency_alert_page.dart';
import 'package:pcttcuongloi/features/map/domain/map_point.dart';
import 'package:pcttcuongloi/features/map/domain/shelters.dart';
import 'package:pcttcuongloi/features/map/presentation/painted_map_canvas.dart';
import 'package:pcttcuongloi/features/warnings/domain/warning.dart';

import 'support/danger_fakes.dart';
import 'support/fakes.dart';
import 'support/harness.dart';

void main() {
  setUpAll(loadFonts);

  group('Khoảng cách', () {
    test('0,001 độ vĩ khoảng 111 m; đối xứng; cùng chỗ là 0', () {
      expect(distanceMeters(22.33, 106.14, 22.331, 106.14), closeTo(111.2, 0.1));
      expect(distanceMeters(22.33, 106.14, 22.331, 106.141), distanceMeters(22.331, 106.141, 22.33, 106.14));
      expect(distanceMeters(22.33, 106.14, 22.33, 106.14), 0);
      // Hướng đông: kinh độ co theo cos(vĩ độ) (22,33° → 0,925).
      expect(distanceMeters(22.33, 106.14, 22.33, 106.141), closeTo(102.9, 0.1));
    });
  });

  group('Điều kiện báo (mục 19)', () {
    final cao = riskPoint(p121, 'cao', stt: 121);

    DangerState assess(LatLon at, List<MapPoint> points, [List<Warning> warnings = const [], String? area = myArea]) =>
        assessDanger(me: at, points: points, warnings: warnings, area: area);

    test('trong 300 m của điểm Cao, Rất cao thì dải nhắc; ngoài 300 m hoặc mức thấp hơn thì không', () {
      expect(Pending.dangerRadius, 300);
      expect(assess(north(p121, 290), [cao]).alert, DangerAlert.reminder);
      expect(assess(north(p121, 290), [cao]).near!.meters, closeTo(290, 0.5));
      expect(assess(north(p121, 310), [cao]).alert, isNull);
      expect(assess(north(p121, 50), [riskPoint(p121, 'rat_cao')]).alert, DangerAlert.reminder);
      for (final code in ['trung_binh', 'thap', null]) {
        expect(assess(north(p121, 50), [riskPoint(p121, code.toString())]).alert, isNull, reason: '$code');
      }
    });

    test('nhiều điểm thì lấy điểm gần nhất; cấp của dải theo mức điểm', () {
      final far = riskPoint(north(p121, 200), 'rat_cao', stt: 2);
      final s = assess(north(p121, 100), [far, cao]);
      expect(s.near!.point.stt, 121);
      expect(s.level, CapLevel.c2); // Cao
      expect(assess(north(p121, 190), [far, cao]).level, CapLevel.c3); // gần điểm Rất cao hơn
    });

    test(
      'khu vực có bản tin cấp 2 đang hiệu lực (trạng thái của máy chủ) thì báo; hết hiệu lực, thu hồi thì không',
      () {
        expect(assess(me, [], [warning()]).alert, DangerAlert.warning);
        expect(assess(me, [], [warning(status: 'het_hieu_luc')]).alert, isNull);
        expect(assess(me, [], [warning(status: 'da_thu_hoi')]).alert, isNull);
        expect(assess(me, [], [warning(cap: 1)]).alert, isNull);
        expect(assess(me, [cao], [warning(cap: 1)]).alert, DangerAlert.reminder);
      },
    );

    test('bản tin không phủ thôn của máy thì không báo; bản tin toàn xã chỉ tính khi máy ở trong xã', () {
      expect(
        assess(
          me,
          [cao],
          [
            warning(areas: ['Khu vực 3']),
          ],
        ).alert,
        DangerAlert.reminder,
      );
      expect(assess(me, [], [warning(areas: [])]).alert, DangerAlert.warning); // khu_vuc rỗng: toàn xã
      expect(assess(me, [], [warning(areas: [])], null).alert, isNull); // ngoài xã
    });

    test('cấp 3 và trong vùng của điểm cùng loại thiên tai thì màn khẩn; khác loại thì chỉ báo bản tin', () {
      final s = assess(me, [cao], [warning(cap: 3)]);
      expect(s.alert, DangerAlert.emergency);
      expect(s.near!.point.stt, 121);
      expect(s.level, CapLevel.c3);
      expect(s.pointKey, 'diem:${cao.key}');

      final flood = riskPoint(p121, 'cao', kind: PointKind.flood, stt: 9);
      expect(assess(me, [flood], [warning(cap: 3)]).alert, DangerAlert.warning); // sạt lở không ghép với điểm ngập
      // `ngap` (ngập, lũ quét) ghép với cả điểm ngập và điểm sạt lở.
      expect(assess(me, [flood], [warning(cap: 3, kind: 'ngap')]).alert, DangerAlert.emergency);
      expect(assess(me, [cao], [warning(cap: 3, kind: 'ngap')]).alert, DangerAlert.emergency);
      expect(assess(me, [], [warning(cap: 3)]).alert, DangerAlert.warning);
      expect(assess(me, [], [warning(cap: 3)]).pointKey, isNull);
    });

    test('bản tin chung (rét, nắng nóng, hạn hán…) và mã lạ không bật hộp báo hay màn khẩn, kể cả cấp 3', () {
      for (final kind in ['chung', 'ma-la']) {
        expect(assess(me, [], [warning(kind: kind)]).alert, isNull, reason: kind);
        expect(assess(me, [cao], [warning(cap: 3, kind: kind)]).alert, DangerAlert.reminder, reason: kind);
      }
      for (final kind in ['sat_lo', 'ngap']) {
        expect(assess(me, [], [warning(kind: kind)]).alert, DangerAlert.warning, reason: kind);
      }
      // Có cả hai loại: hộp báo theo bản tin gắn với địa điểm.
      expect(assess(me, [], [warning(id: 1, cap: 3, kind: 'chung'), warning(id: 2)]).warning!.id, 2);
    });

    test('bản tin chưa tới giờ hiệu lực không báo', () {
      expect(assess(me, [cao], [warning(cap: 3, status: 'chua_hieu_luc')]).alert, DangerAlert.reminder);
    });

    test('cấp 3 ngoài 300 m của điểm thì chưa bật màn khẩn', () {
      expect(assess(north(p121, 320), [cao], [warning(cap: 3)]).alert, DangerAlert.warning);
    });
  });

  group('Khu vực của vị trí (tên điểm đo, mục 3.1 của docs/doi-chieu-api.md)', () {
    Json polygon(String name, double w, double s, double e, double n) => {
      'properties': {'ten': name},
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [
            [w, s],
            [e, s],
            [e, n],
            [w, n],
            [w, s],
          ],
        ],
      },
    };
    final hamlets = {
      'features': [polygon('Xóm A', 106.13, 22.32, 106.15, 22.34), polygon('Xóm B', 106.17, 22.28, 106.19, 22.30)],
    };
    final border = {
      'features': [polygon('Cường Lợi', 106.10, 22.25, 106.25, 22.40)],
    };
    const points = <AreaPoint>[
      (name: 'Khu vực 2', lat: 22.33178, lon: 106.14581),
      (name: 'Khu vực 5', lat: 22.29538, lon: 106.18434),
    ];

    test('có khu_vuc_cua_thon: xóm chứa vị trí theo tên rồi tra khu vực; ngoài mọi xóm là ngoài xã', () {
      const map = {'Xóm A': 'Khu vực 5', 'Xóm B': 'Khu vực 2'};
      expect(areaAt(me, areaOfHamlet: map, hamlets: hamlets, border: border, points: points), 'Khu vực 5');
      expect(
        areaAt((lat: 22.26, lon: 106.11), areaOfHamlet: map, hamlets: hamlets, border: border, points: points),
        isNull,
      );
      expect(areaOfHamletName('Xóm B', areaOfHamlet: map, hamlets: hamlets, points: points), 'Khu vực 2');
    });

    test('chưa có khu_vuc_cua_thon: điểm đo gần nhất, chỉ khi ở trong ranh giới xã', () {
      expect(areaAt(me, areaOfHamlet: null, hamlets: hamlets, border: border, points: points), 'Khu vực 2');
      expect(areaAt((lat: 21, lon: 105), areaOfHamlet: null, hamlets: hamlets, border: border, points: points), isNull);
      expect(areaAt(me, areaOfHamlet: null, hamlets: hamlets, border: null, points: points), isNull);
      // Điểm thời tiết mặc định của xóm: điểm đo gần tâm xóm nhất.
      expect(areaOfHamletName('Xóm B', areaOfHamlet: null, hamlets: hamlets, points: points), 'Khu vực 5');
      expect(areaOfHamletName('Xóm lạ', areaOfHamlet: null, hamlets: hamlets, points: points), isNull);
    });
  });

  group('Tên khu vực của máy chủ kèm toạ độ', () {
    const kv4 = 'Khu vực 4 (22.296, 106.146)';
    const kv6 = 'Khu vực 6 (22.259, 106.223)';
    // Điểm đo Khu vực 4 trong test/data/thoi_tiet_diem.json: máy đứng đúng chỗ này là ở Khu vực 4.
    const atKv4 = (lat: 22.29566, lon: 106.14551);

    test('bỏ phần "(…)" ở cuối tên', () {
      expect(areaName(kv4), 'Khu vực 4');
      expect(areaName('Khu vực 4'), 'Khu vực 4');
      expect(areaName('Trung tâm xã'), 'Trung tâm xã');
      expect(warning(areas: const [kv4, kv6]).areas, ['Khu vực 4', 'Khu vực 6']);
      expect(warning(areas: const [kv4, kv6]).areaText, 'Khu vực 4, Khu vực 6');
    });

    test('máy ở Khu vực 4 được tính là trong vùng bản tin "$kv4"', () {
      final w = warning(areas: const [kv4, kv6]);
      expect(warningCovers(w, 'Khu vực 4'), isTrue);
      expect(warningCovers(w, 'Khu vực 5'), isFalse);
      expect(assessDanger(me: atKv4, points: const [], warnings: [w], area: 'Khu vực 4').alert, DangerAlert.warning);
    });

    testWidgets('trong app: máy ở Khu vực 4, bản tin cấp 2 "$kv4": hộp báo, khu vực hiện không kèm toạ độ', (
      tester,
    ) async {
      final env = dangerEnv(
        at: atKv4,
        overrides: {
          '/api/canh-bao': {
            'items': [
              warningJson(id: 41, areas: const [kv4, kv6]),
            ],
          },
        },
      );
      phone(tester);
      await pumpApp(tester, env);
      expect(find.byType(WarningAlertDialog), findsOneWidget);
      expect(find.text('Nguy cơ sạt lở đất · Khu vực 4, Khu vực 6'), findsOneWidget);
      expect(find.textContaining('22.296'), findsNothing);
    });

    testWidgets('chi tiết bản tin: khu vực của thôn (Khu vực 4) đứng đầu, không kèm toạ độ', (tester) async {
      final env = TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/canh-bao': {
              'items': [
                warningJson(id: 41, cap: 1, areas: const [kv6, kv4]),
              ],
            },
          },
        ),
      )..user.values[UserKey.hamlet] = '[MẪU] Xóm Mẫu Bản Chang'; // tâm xóm gần điểm đo Khu vực 4 nhất
      phone(tester);
      await pumpApp(tester, env);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/tin-tuc/canh-bao/41');
      await tester.pumpAndSettle();
      final mine = find.text('Khu vực 4 - khu vực của bạn');
      expect(mine, findsOneWidget);
      final m = tester.getTopLeft(mine), k = tester.getTopLeft(find.text('Khu vực 6'));
      expect(m.dy < k.dy || (m.dy == k.dy && m.dx < k.dx), isTrue, reason: 'khu vực của bạn đứng trước');
      expect(find.textContaining('22.296'), findsNothing);
    });
  });

  group('Giới hạn mỗi điểm 6 giờ', () {
    late DateTime wall;
    late Duration mono;
    AlertLimiter limiter([Map<String, Object?> saved = const {}]) =>
        AlertLimiter(saved: saved, wallNow: () => wall, elapsed: () => mono);

    setUp(() {
      wall = DateTime(2026, 12, 10, 14);
      mono = const Duration(hours: 100);
    });

    test('đã báo thì 6 giờ sau mới báo lại; điểm khác vẫn báo', () {
      expect(Pending.dangerRepeat, const Duration(hours: 6));
      final l = limiter();
      expect(l.canAlert('a'), isTrue);
      l.mark('a');
      mono += const Duration(hours: 5, minutes: 59);
      wall = wall.add(const Duration(hours: 5, minutes: 59));
      expect(l.canAlert('a'), isFalse);
      expect(l.canAlert('b'), isTrue);
      mono += const Duration(minutes: 1);
      expect(l.canAlert('a'), isTrue);
    });

    test('vặn giờ máy tới hay lùi khi app đang mở không đổi giới hạn', () {
      final l = limiter()..mark('a');
      wall = wall.add(const Duration(hours: 7)); // vặn tới
      mono += const Duration(minutes: 10);
      expect(l.canAlert('a'), isFalse);
      wall = wall.subtract(const Duration(days: 3)); // vặn lùi
      mono += const Duration(hours: 6);
      expect(l.canAlert('a'), isTrue);
    });

    test('mở lại app: nhớ lần báo đã lưu; giờ máy bị lùi thì chỉ chặn thêm tối đa 6 giờ, không chặn mãi', () {
      final first = limiter()..mark('a');
      final saved = first.toJson();
      expect(saved.keys, ['a']);

      wall = wall.add(const Duration(hours: 2));
      mono = Duration.zero; // máy khởi động lại: đồng hồ đơn điệu chạy lại từ 0
      final reopened = limiter(saved);
      expect(reopened.canAlert('a'), isFalse);
      mono += const Duration(hours: 4);
      expect(reopened.canAlert('a'), isTrue);

      // Giờ máy lùi 2 ngày: lần báo đã lưu nằm ở tương lai.
      wall = DateTime(2026, 12, 8, 14);
      mono = Duration.zero;
      final back = limiter(saved);
      expect(back.canAlert('a'), isFalse);
      mono += const Duration(hours: 6);
      expect(back.canAlert('a'), isTrue);
    });

    test('lần báo quá 6 giờ không lưu nữa; dữ liệu hỏng thì bỏ qua', () {
      final l = limiter({'cu': DateTime(2026, 12, 10, 7).toIso8601String(), 'hong': 'abc', 'so': 3})..mark('moi');
      expect(l.canAlert('cu'), isTrue);
      expect(l.toJson().keys, ['moi']);
    });
  });

  group('Trong app', () {
    testWidgets(
      'trong vùng 300 m của điểm Cao, không có bản tin ở khu vực: dải nhắc trên Trang chủ và Bản đồ, không báo',
      (tester) async {
        // Dữ liệu xóm mẫu không phủ vị trí máy: bản tin Rét hại toàn xã không tính.
        final env = dangerEnv();
        phone(tester);
        await pumpApp(tester, env);
        expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsOneWidget);
        expect(find.text('Nguy cơ Cao · cách khoảng 150 m'), findsOneWidget);
        expect(find.byType(WarningAlertDialog), findsNothing);
        expect(find.byType(EmergencyAlertPage), findsNothing);
        expect(env.alarm.starts, isEmpty);

        await openTab(tester, 'Bản đồ');
        expect(find.text('Bạn đang ở gần điểm sạt lở #121').hitTestable(), findsOneWidget);
        final scene = tester.widget<PaintedMapCanvas>(find.byType(PaintedMapCanvas)).args.scene;
        expect(scene.userLevel, CapLevel.c2);
        expect(scene.dangerRadius, 300);

        // "Xem" mở chi tiết điểm.
        await tester.tap(find.bySemanticsLabel('Xem Điểm sạt lở #121').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('Mức nguy cơ: Cao'), findsOneWidget);
      },
    );

    testWidgets('"Xem" trên Trang chủ mở tab Bản đồ ở chi tiết điểm', (tester) async {
      phone(tester);
      await pumpApp(tester, dangerEnv());
      await tester.tap(find.bySemanticsLabel('Xem Điểm sạt lở #121'));
      await tester.pumpAndSettle();
      expect(find.text('Mức nguy cơ: Cao'), findsOneWidget);
    });

    testWidgets('đi ra khỏi vùng thì dải biến mất; theo dõi vị trí dừng khi app chạy nền, chạy lại khi mở', (
      tester,
    ) async {
      final env = dangerEnv();
      phone(tester);
      await pumpApp(tester, env);
      expect(env.location.watchers, 1);
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsOneWidget);

      env.location.moveTo(north(p121, 400));
      await tester.pumpAndSettle();
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsNothing);

      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      expect(env.location.watchers, 0);
      env.location.moveTo(me); // không ai nghe khi app chạy nền
      await tester.pumpAndSettle();
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsNothing);

      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      expect(env.location.watchers, 1);
      env.location.moveTo(north(p121, 100));
      await tester.pumpAndSettle();
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsOneWidget);
    });

    testWidgets('danh mục có khu_vuc_cua_thon: báo theo khu vực của xóm chứa vị trí, không theo điểm đo gần nhất', (
      tester,
    ) async {
      // Vị trí trong xóm "Xóm 2" (lớp xóm thay thế); danh mục ghép Xóm 2 với Khu vực 6, bản tin ở Khu vực 6.
      final catalog = {
        ...jsonDecode(File('assets/fixtures/danh_muc.json').readAsStringSync()) as Json,
        'thon': ['Xóm 2'],
        'khu_vuc_cua_thon': {'Xóm 2': 'Khu vực 6'},
      };
      final env = dangerEnv(
        overrides: {
          ...level2(),
          '/api/danh-muc': catalog,
          '/api/canh-bao': {
            'items': [
              warningJson(id: 40, areas: const ['Khu vực 6']),
            ],
          },
        },
      );
      phone(tester);
      await pumpApp(tester, env);
      expect(find.byType(WarningAlertDialog), findsOneWidget);
      expect(env.user.values[UserKey.warnedWarnings], [40]);
    });

    testWidgets('chú giải có dòng vòng nguy hiểm, con số và mức lấy từ Pending', (tester) async {
      phone(tester);
      await pumpApp(tester, TestEnv());
      await openTab(tester, 'Bản đồ');
      await tester.tap(find.bySemanticsLabel('Chú giải').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Vòng 300 m quanh điểm nguy cơ Cao, Rất cao'), findsOneWidget);
    });

    testWidgets('chưa có quyền vị trí: không theo dõi, không hỏi quyền, không báo', (tester) async {
      final env = TestEnv(location: FakeLocation(position: me));
      phone(tester);
      await pumpApp(tester, env);
      expect(env.location.watchers, 0);
      expect(env.location.requests, 0);
      expect(env.prompts, isEmpty);
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsNothing);
    });

    testWidgets(
      'bản tin cấp 2 sạt lở: hộp báo kèm một tiếng báo, mỗi bản tin một lần trên máy; bản tin chung không bật hộp',
      (tester) async {
        final env = dangerEnv(overrides: level2());
        phone(tester);
        await pumpApp(tester, env);
        expect(find.byType(WarningAlertDialog), findsOneWidget);
        expect(find.text('Nguy cơ sạt lở đất · Khu vực 2'), findsOneWidget);
        expect(env.alarm.starts, [false]);
        expect(env.user.values[UserKey.warnedWarnings], [31]);
        expect(env.user.values[UserKey.dangerAlerts], isNull); // giới hạn 6 giờ chỉ dành cho màn khẩn

        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();
        expect(find.byType(WarningAlertDialog), findsNothing); // bản tin rét hại không bật hộp

        // Đi ra rồi quay lại, mở lại app sau 7 giờ: bản tin đã báo không bật lại.
        env.location.moveTo(north(p121, 2000));
        await tester.pumpAndSettle();
        env.location.moveTo(me);
        await tester.pumpAndSettle();
        expect(find.byType(WarningAlertDialog), findsNothing);
        env.now = env.now.add(const Duration(hours: 7));
        await pumpApp(tester, env, key: UniqueKey());
        expect(find.byType(WarningAlertDialog), findsNothing);
        expect(env.alarm.starts, [false]);
      },
    );

    testWidgets('hộp báo cấp 2: "Xem bản tin" mở bản tin', (tester) async {
      phone(tester);
      await pumpApp(tester, dangerEnv(overrides: level2()));
      await tester.tap(find.text('Xem bản tin'));
      await tester.pumpAndSettle();
      expect(find.byType(WarningAlertDialog), findsNothing);
      expect(find.text('Rời khỏi nhà sát taluy'), findsOneWidget);
    });

    testWidgets('chỉ có bản tin chung (rét hại) cấp 2 ở khu vực: không bật hộp báo, không kêu', (tester) async {
      final env = dangerEnv(overrides: {'/api/ban-do/lop/xom.geojson': xomAroundMe});
      phone(tester);
      await pumpApp(tester, env);
      expect(find.byType(WarningAlertDialog), findsNothing);
      expect(env.alarm.starts, isEmpty);
      // Dải cảnh báo trên Trang chủ: bản tin chung lấy tiêu đề làm tên.
      expect(find.text('Cảnh báo rét hại trên địa bàn xã Cường Lợi'), findsOneWidget);
    });

    Future<List<Object?>> mockLauncher(WidgetTester tester) async {
      final launched = <Object?>[];
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        launched.add(call.arguments);
        return true;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      return launched;
    }

    testWidgets('cấp 3 và trong vùng điểm sạt lở: màn khẩn, âm báo lặp; "Tắt âm báo", "Tôi đã an toàn"', (
      tester,
    ) async {
      final env = dangerEnv(overrides: level3());
      phone(tester);
      await pumpApp(tester, env);
      expect(find.byType(EmergencyAlertPage), findsOneWidget);
      expect(find.text('Cấp 3 - Rất cao'), findsOneWidget);
      expect(find.text('Bạn đang cách điểm sạt lở #121 khoảng 150 m'), findsOneWidget);
      expect(find.text('3. Theo dõi loa xã'), findsOneWidget);
      expect(find.text('4. Chuẩn bị đèn pin'), findsNothing); // tối đa 3 việc
      expect(env.alarm.starts, [true]);
      expect(env.alarm.sounding, isTrue);

      await tester.tap(find.text('Tắt âm báo'));
      await tester.pumpAndSettle();
      expect(env.alarm.sounding, isFalse);
      expect(find.text('Đã tắt âm báo'), findsOneWidget);

      await tester.tap(find.text('Tôi đã an toàn'));
      await tester.pumpAndSettle();
      expect(find.byType(EmergencyAlertPage), findsNothing);
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsOneWidget); // vẫn còn dải nhắc

      await pumpApp(tester, env, key: UniqueKey()); // mở lại app trong 6 giờ
      expect(find.byType(EmergencyAlertPage), findsNothing);
    });

    testWidgets('màn khẩn: âm báo tự tắt sau 60 giây; "Gọi 112" mở trình gọi; chỉ đường tới khu sơ tán gần nhất', (
      tester,
    ) async {
      final launched = await mockLauncher(tester);
      final env = dangerEnv(overrides: level3());
      phone(tester);
      await pumpApp(tester, env);
      expect(env.alarm.sounding, isTrue);
      await tester.pump(const Duration(seconds: 59));
      expect(env.alarm.sounding, isTrue);
      await tester.pump(const Duration(seconds: 1));
      expect(env.alarm.sounding, isFalse);
      expect(find.text('Đã tắt âm báo'), findsOneWidget);

      await tester.tap(find.text('Gọi 112'));
      await tester.pumpAndSettle();
      expect(launched.toString(), contains('tel:112'));

      await tester.tap(find.text('Chỉ đường tới khu sơ tán gần nhất'));
      await tester.pumpAndSettle();
      expect(launched.last.toString(), contains('google.com/maps/dir'));
    });

    testWidgets('bấm nút bất kỳ là tắt âm báo', (tester) async {
      await mockLauncher(tester);
      final env = dangerEnv(overrides: level3());
      phone(tester);
      await pumpApp(tester, env);
      await tester.tap(find.text('Gọi 112'));
      await tester.pumpAndSettle();
      expect(env.alarm.sounding, isFalse);
      expect(env.alarm.stops, greaterThan(0));
    });

    testWidgets('màn khẩn ở cỡ chữ 200% không vỡ bố cục', (tester) async {
      final env = dangerEnv(overrides: level3());
      phone(tester, scale: 2);
      await pumpApp(tester, env);
      expect(find.byType(EmergencyAlertPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Nút ghim ở đáy: thấy và bấm được ngay, không phải cuộn.
      for (final b in ['Gọi 112', 'Chỉ đường tới khu sơ tán gần nhất', 'Tắt âm báo', 'Tôi đã an toàn']) {
        expect(find.text(b).hitTestable(), findsOneWidget, reason: b);
      }
      await tester.tap(find.text('Tôi đã an toàn'));
      await tester.pumpAndSettle();
    });

    testWidgets('đường dẫn màn khẩn không mở thẳng được (thiếu trạng thái thì về Trang chủ)', (tester) async {
      phone(tester);
      await pumpApp(tester, TestEnv());
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(emergencyAlertPath);
      await tester.pumpAndSettle();
      expect(find.byType(EmergencyAlertPage), findsNothing);
      expect(find.text('Tình hình hôm nay'), findsOneWidget);
    });
  });
}
