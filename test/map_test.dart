import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/features/map/domain/shelters.dart';
import 'package:pcttcuongloi/features/catalog/domain/areas.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/network/json_api.dart';
import 'package:pcttcuongloi/core/theme/tokens.dart';
import 'package:pcttcuongloi/core/utils/format.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/features/map/data/forecast_repository.dart';
import 'package:pcttcuongloi/features/map/data/map_prefs.dart';
import 'package:pcttcuongloi/features/map/domain/forecast.dart';
import 'package:pcttcuongloi/features/map/domain/map_index.dart';
import 'package:pcttcuongloi/features/map/domain/map_point.dart';
import 'package:pcttcuongloi/features/map/presentation/layer_sheet.dart';
import 'package:pcttcuongloi/features/map/presentation/map_canvas.dart';
import 'package:pcttcuongloi/features/map/presentation/map_sheets.dart';
import 'package:pcttcuongloi/features/map/presentation/map_symbols.dart';
import 'package:pcttcuongloi/features/map/presentation/painted_map_canvas.dart';
import 'package:pcttcuongloi/features/map/presentation/point_sheet.dart';
import 'package:pcttcuongloi/features/map/presentation/timeline_bar.dart';
import 'package:pcttcuongloi/features/permissions/permission_page.dart';

import 'support/fakes.dart';
import 'support/forecast_fakes.dart';
import 'support/harness.dart';

Future<void> openMap(WidgetTester tester, TestEnv env, {double scale = 1}) async {
  phone(tester, scale: scale);
  await pumpApp(tester, env);
  await openTab(tester, 'Bản đồ');
}

Future<void> goTo(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Navigator).first)).go(path);
  await tester.pumpAndSettle();
}

MapScene scene(WidgetTester tester) => tester.widget<PaintedMapCanvas>(find.byType(PaintedMapCanvas)).args.scene;

PaintedMapCanvasState canvas(WidgetTester tester) => tester.state<PaintedMapCanvasState>(find.byType(PaintedMapCanvas));

Finder inSheet(String text) => find.descendant(of: find.byType(LayerSheet), matching: find.text(text));

Finder chip(String label) => find.widgetWithText(AppChip, label).hitTestable();

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> tapLabel(WidgetTester tester, String label) => tap(tester, find.bySemanticsLabel(label).hitTestable());

/// Phóng tới điểm rồi chạm đúng vào nó (cả xã có 181 điểm, nhìn toàn xã thì chấm chồng nhau).
Future<void> tapPoint(WidgetTester tester, MapPoint p) async {
  await canvas(tester).moveTo(p.position, pointZoom);
  await tester.pumpAndSettle();
  await tester.tapAt(tester.getTopLeft(find.byType(PaintedMapCanvas)) + canvas(tester).offsetOf(p.position));
  await tester.pumpAndSettle();
}

MapPoint point(WidgetTester tester, int stt, [PointKind kind = PointKind.landslide]) =>
    scene(tester).points.firstWhere((p) => p.stt == stt && p.kind == kind);

Map<String, Object?> savedMap(TestEnv env) =>
    (env.user.values[UserKey.settings]! as Map)['ban_do'] as Map<String, Object?>;

void main() {
  setUpAll(loadFonts);

  group('Màn Bản đồ', () {
    testWidgets(
      'mở tab: chip thiên tai, 4 nút nổi có nhãn, vẽ đủ điểm và ranh giới; chưa bật lớp thì không có thanh thời gian',
      (tester) async {
        await openMap(tester, TestEnv());
        for (final h in hazardChoices(
          ForecastIndex.fromJson(jsonDecode(File('test/data/du-bao.json').readAsStringSync()) as Map<String, Object?>),
        )) {
          expect(find.widgetWithText(AppChip, h.label), findsOneWidget);
        }
        for (final label in ['Lớp bản đồ', 'Chú giải', 'Vị trí của tôi', 'Xem toàn xã', 'Tìm kiếm']) {
          expect(find.bySemanticsLabel(label).hitTestable(), findsOneWidget, reason: label);
        }
        final s = scene(tester);
        expect(s.points, hasLength(131 + 4 + 33 + 17)); // sạt lở, lũ quét (điểm giả), ngập, khu sơ tán
        expect(s.border, isNotEmpty);
        expect(s.offline, isFalse);
        expect(s.grid, isNull);
        expect(find.byType(TimelineBar), findsNothing);
        // Khu sơ tán vẽ dưới cùng, điểm nguy cơ cao vẽ trên cùng.
        expect(s.points.first.kind, PointKind.shelter);
        expect(s.points.last.level, 'Rất cao');
      },
    );

    testWidgets('chạm chip Sạt lở: bật lớp lưới, thanh thời gian ở mốc hiện tại; chạm lại thì tắt; lớp được lưu', (
      tester,
    ) async {
      final env = TestEnv();
      await openMap(tester, env);
      await tap(tester, chip('Sạt lở'));
      expect(find.byType(TimelineBar), findsOneWidget);
      expect(find.text('14:00 hôm nay, 10/12'), findsOneWidget);
      expect(scene(tester).grid?.layer.key, 'sat_lo');
      // Giờ 14:00 ở Việt Nam là 07:00 UTC: tên tệp theo UTC như web.
      expect(env.api.calls, contains('/api/ban-do/du-bao/gio/2026121007.json?v=9ed5fc689b'));
      expect(env.api.calls.where((c) => c.startsWith('/api/ban-do/du-bao/luoi.geojson')), hasLength(1));
      expect(savedMap(env)['lop'], 'sat_lo');

      // Mỗi lúc chỉ một lớp lưới: chọn Lũ lụt thay Sạt lở.
      await tap(tester, chip('Lũ lụt'));
      expect(scene(tester).grid?.layer.key, 'lu');
      expect(tester.widget<AppChip>(find.widgetWithText(AppChip, 'Sạt lở')).selected, isFalse);

      await tap(tester, chip('Lũ lụt'));
      expect(find.byType(TimelineBar), findsNothing);
      expect(scene(tester).grid, isNull);
      expect(savedMap(env)['lop'], isNull);
    });

    testWidgets('chip thiên tai theo các lớp có trong /api/ban-do/du-bao; thiên tai chưa có lớp thì ẩn chip', (
      tester,
    ) async {
      final index = jsonDecode(File('test/data/du-bao.json').readAsStringSync()) as Map<String, Object?>;
      final lop = [
        for (final l in (index['lop']! as List).cast<Map<String, Object?>>())
          if (l['khoa'] != 'nang_nong') l, // máy chủ thật đã bỏ lớp nắng nóng
        {
          ...(index['lop']! as List).cast<Map<String, Object?>>().firstWhere((l) => l['khoa'] == 'lu'),
          'khoa': 'ngap_ung',
          'nhan': 'Nguy cơ ngập úng',
          'nhom': 'Lũ',
        }, // lớp thiên tai máy chủ thêm sau
      ];
      await openMap(
        tester,
        TestEnv(
          api: RecordedApi(
            overrides: {
              '/api/ban-do/du-bao': {...index, 'lop': lop},
            },
          ),
        ),
      );
      final chips = tester.widgetList<AppChip>(find.byType(AppChip)).map((c) => c.label).toList();
      expect(chips, ['Sạt lở', 'Lũ lụt', 'Cháy rừng', 'Rét', 'Hạn hán', 'Nguy cơ ngập úng']);
      expect(chips, isNot(contains('Lũ quét lũ ống')), reason: 'chưa có lớp dự báo lũ quét');
      expect(chips, isNot(contains('Mưa')), reason: 'lớp thời tiết nằm ở thẻ Đầu vào');
      expect(hazardChoices(null), isEmpty);
    });

    testWidgets('thanh thời gian: mở rộng, chọn giờ, chọn ngày, phát rồi dừng, đổi tốc độ', (tester) async {
      final env = TestEnv();
      await openMap(tester, env);
      await tap(tester, chip('Sạt lở'));
      await tapLabel(tester, 'Mở rộng thanh thời gian');
      expect(find.text('14:00, 10/12'), findsOneWidget);
      expect(find.text('T5 10'), findsOneWidget);

      await tapLabel(tester, frameLabel(ForecastPeriod.gio, DateTime(2026, 12, 10, 16), testNow));
      expect(find.text('16:00, 10/12'), findsOneWidget);
      expect(
        env.api.calls,
        contains('/api/ban-do/du-bao/gio/2026121009.json?v=${_version(DateTime(2026, 12, 10, 16))}'),
      );

      // Chọn ngày khác: giữ giờ đang xem.
      await tapLabel(tester, 'T6, 11/12');
      expect(find.text('16:00, 11/12'), findsOneWidget);

      await tapLabel(tester, 'Phát');
      expect(find.bySemanticsLabel('Tạm dừng'), findsOneWidget);
      // Mốc sau chưa tải: nhịp đầu tải, nhịp sau mới chuyển.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
      }
      expect(find.text('16:00, 11/12'), findsNothing);
      await tapLabel(tester, 'Tốc độ 4x');
      await tapLabel(tester, 'Tạm dừng');
      expect(find.bySemanticsLabel('Phát'), findsOneWidget);
    });

    Future<void> startPlaying(WidgetTester tester) async {
      await tap(tester, chip('Sạt lở'));
      await tapLabel(tester, 'Phát');
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
      }
      expect(find.text('14:00 hôm nay, 10/12'), findsNothing); // đã chạy sang mốc sau
    }

    String shownTime(WidgetTester tester) => tester
        .widgetList<Text>(find.descendant(of: find.byType(TimelineBar), matching: find.byType(Text)))
        .map((t) => t.data ?? '')
        .firstWhere((t) => t.contains(':'));

    testWidgets('rời tab Bản đồ thì dừng phát; quay lại vẫn ở mốc đang xem, không tự phát tiếp', (tester) async {
      await openMap(tester, TestEnv());
      await startPlaying(tester);
      final at = shownTime(tester);
      await openTab(tester, 'Trang chủ');
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await openTab(tester, 'Bản đồ');
      expect(shownTime(tester), at);
      expect(find.bySemanticsLabel('Phát'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(shownTime(tester), at);
    });

    testWidgets('app chạy nền thì dừng phát; quay lại vẫn ở mốc đang xem', (tester) async {
      await openMap(tester, TestEnv());
      await startPlaying(tester);
      final at = shownTime(tester);
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump(const Duration(seconds: 3));
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
      expect(shownTime(tester), at);
      expect(find.bySemanticsLabel('Phát'), findsOneWidget);
    });

    testWidgets('"hôm nay" theo giờ máy chủ (bay_gio), không theo đồng hồ máy', (tester) async {
      final env = TestEnv()..now = testNow.add(const Duration(days: 1)); // đồng hồ máy chạy nhanh một ngày
      await openMap(tester, env);
      await tap(tester, chip('Sạt lở'));
      expect(find.text('14:00 hôm nay, 10/12'), findsOneWidget);
    });

    testWidgets('giảm chuyển động: không có nút phát và tốc độ', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openMap(tester, TestEnv());
      await tap(tester, chip('Sạt lở'));
      await tapLabel(tester, 'Mở rộng thanh thời gian');
      expect(find.bySemanticsLabel('Phát'), findsNothing);
      expect(find.bySemanticsLabel('Tốc độ 2x'), findsNothing);
    });

    testWidgets('liên kết /ban-do?lop=ret (từ bản tin): bật lớp Rét, thanh thời gian theo ngày', (tester) async {
      phone(tester);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/ban-do?lop=ret');
      expect(tester.widget<AppChip>(find.widgetWithText(AppChip, 'Rét')).selected, isTrue);
      expect(find.text('hôm nay, 10/12'), findsOneWidget);
      await tapLabel(tester, 'Mở rộng thanh thời gian');
      // Lớp theo ngày: một dòng ô, không có dòng ô giờ.
      expect(find.text('T5 10'), findsOneWidget);
      expect(find.text('14'), findsNothing);
    });

    testWidgets('chạm vào điểm #122: bảng chi tiết, vòng chọn, đóng thì bỏ chọn; kéo lên toàn màn hình', (
      tester,
    ) async {
      await openMap(tester, TestEnv());
      final p = point(tester, 122);
      await tapPoint(tester, p);
      expect(find.text('Điểm sạt lở #122'), findsOneWidget);
      expect(find.text('Mức nguy cơ: Trung bình'), findsOneWidget);
      expect(find.text('Theo khảo sát 22/10/2026'), findsOneWidget);
      expect(find.text('Taluy đường giao thông'), findsOneWidget);
      expect(find.text('>30°'), findsOneWidget);
      expect(find.text('Rừng trồng'), findsOneWidget);
      expect(find.text('Chỉ đường'), findsOneWidget);
      expect(scene(tester).selected?.key, p.key);

      final half = tester.getTopLeft(find.byType(PointDetail)).dy;
      await tester.drag(find.text('Điểm sạt lở #122'), const Offset(0, -500));
      await tester.pumpAndSettle();
      // Toàn màn hình: bảng lên sát dưới thanh tiêu đề (khung của tab bắt đầu ở 24 + 48).
      expect(tester.getTopLeft(find.byType(PointDetail)).dy, lessThan(half - 150));
      final list = find.descendant(of: find.byType(PointDetail), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.textContaining('Ảnh khảo sát ('), 200, scrollable: list);
      await tester.scrollUntilVisible(find.text('Ghi chú'), 200, scrollable: list);
      await tester.scrollUntilVisible(find.bySemanticsLabel('Đóng'), -300, scrollable: list);

      await tapLabel(tester, 'Đóng');
      expect(find.text('Điểm sạt lở #122'), findsNothing);
      expect(scene(tester).selected, isNull);
    });

    testWidgets('Chỉ đường mở ứng dụng bản đồ của máy; không mở được thì báo', (tester) async {
      final launched = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          launched.add(call.arguments);
          return false;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          null,
        ),
      );
      await openMap(tester, TestEnv());
      final p = point(tester, 165, PointKind.shelter);
      await tapPoint(tester, p);
      expect(find.text('Khu sơ tán #165'), findsOneWidget);
      await tap(tester, find.text('Chỉ đường'));
      expect(launched.toString(), contains('destination=${p.lat},${p.lon}'));
      expect(find.text('Không mở được ứng dụng bản đồ trên máy.'), findsOneWidget);
    });

    testWidgets('tìm kiếm: không dấu, số hiệu lên đầu, toạ độ, không có kết quả, Huỷ; chọn dòng thì mở chi tiết', (
      tester,
    ) async {
      await openMap(tester, TestEnv());
      await tapLabel(tester, 'Tìm kiếm');
      final field = find.byType(TextField).hitTestable();
      expect(tester.widget<TextField>(field).autofocus, isTrue);

      await tester.enterText(field, 't');
      await tester.pumpAndSettle();
      expect(find.textContaining('kết quả cho'), findsNothing); // dưới 2 ký tự

      await tester.enterText(field, 'TALUY DUONG');
      await tester.pumpAndSettle();
      expect(find.text('12 kết quả cho “TALUY DUONG”'), findsOneWidget);

      await tester.enterText(field, '22.33, 106.14');
      await tester.pumpAndSettle();
      expect(find.text('Đến toạ độ 22.33000, 106.14000'), findsOneWidget);

      await tester.enterText(field, 'cầu treo');
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy kết quả phù hợp'), findsOneWidget);

      await tester.enterText(field, '#122');
      await tester.pumpAndSettle();
      final first = find.textContaining('#122 - ').first;
      await tap(tester, first);
      expect(find.byType(TextField).hitTestable(), findsNothing);
      expect(find.text('Điểm sạt lở #122'), findsOneWidget);
      expect(canvas(tester).offsetOf(point(tester, 122).position), isNot(Offset.zero));

      await tapLabel(tester, 'Đóng');
      await tapLabel(tester, 'Tìm kiếm');
      await tap(tester, find.text('Huỷ'));
      expect(find.byType(PaintedMapCanvas).hitTestable(), findsOneWidget);
    });

    testWidgets('tìm điểm ngập khi lớp điểm ngập đang tắt: tự bật lớp', (tester) async {
      final env = TestEnv();
      env.user.values[UserKey.settings] = {
        'ban_do': {
          'an': ['diem-ngap'],
        },
      };
      await openMap(tester, env);
      expect(scene(tester).points.where((p) => p.kind == PointKind.flood), isEmpty);
      await tapLabel(tester, 'Tìm kiếm');
      await tester.enterText(find.byType(TextField).hitTestable(), '#132');
      await tester.pumpAndSettle();
      await tap(tester, find.textContaining('#132 - ').first);
      expect(find.text('Điểm ngập #132'), findsOneWidget);
      expect(scene(tester).points.where((p) => p.kind == PointKind.flood), hasLength(33));
    });

    testWidgets('bảng lớp: thẻ Thiên tai có mức hiện tại, chọn lớp thì đóng bảng; thẻ Nền đổi nền và tắt lớp điểm', (
      tester,
    ) async {
      final env = TestEnv();
      await openMap(tester, env);
      await tapLabel(tester, 'Lớp bản đồ');
      expect(find.text('Lớp bản đồ'), findsOneWidget);
      // Sạt lở 5,57 điểm lúc 14:00 → mức "Trung bình" theo `muc` của lớp.
      expect(find.text('Trung bình'), findsWidgets);
      expect(inSheet('Lũ quét lũ ống'), findsNothing, reason: 'chưa có lớp dự báo lũ quét');
      expect(find.textContaining('cập nhật 14:15, 10/12'), findsOneWidget);
      await tap(tester, inSheet('Cháy rừng'));
      expect(find.text('Lớp bản đồ'), findsNothing);
      expect(scene(tester).grid?.layer.key, 'chay_rung');

      await tapLabel(tester, 'Lớp bản đồ');
      await tap(tester, inSheet('Đầu vào'));
      expect(find.text('${fmtNum(17.65)} °C'), findsOneWidget); // nhiệt độ lớn nhất lúc 14:00
      await tap(tester, inSheet('Nền'));
      await tapLabel(tester, 'Bản đồ vệ tinh');
      expect(scene(tester).base, MapBase.satellite);
      await tester.ensureVisible(inSheet('Điểm ngập'));
      await tap(tester, inSheet('Điểm ngập'));
      expect(scene(tester).points, hasLength(131 + 4 + 17)); // sạt lở, lũ quét (điểm giả), khu sơ tán
      expect(savedMap(env)['nen'], 'satellite');
      expect(savedMap(env)['an'], ['diem-ngap']);
    });

    testWidgets('chú giải: nhóm lớp lưới (mức và đơn vị), mức nguy cơ của điểm, đường và vùng', (tester) async {
      await openMap(tester, TestEnv());
      await tapLabel(tester, 'Chú giải');
      expect(find.textContaining('Nguy cơ sạt lở'), findsNothing); // chưa bật lớp lưới
      expect(find.text('Mức nguy cơ của điểm (theo khảo sát)'), findsOneWidget);
      for (final level in ['Chưa đánh giá', 'Thấp', 'Trung bình', 'Cao', 'Rất cao']) {
        expect(find.text(level), findsOneWidget, reason: level);
      }
      expect(find.text('Điểm sạt lở (tròn)'), findsOneWidget);
      expect(find.text('Điểm ngập (hình thoi)'), findsOneWidget);
      // Lớp lũ quét của máy chủ chưa có điểm nào (count 0): không chú giải.
      expect(find.textContaining('Điểm lũ quét'), findsNothing);
      expect(find.text('Ranh giới xã'), findsOneWidget);
      expect(find.text('Khu sơ tán'), findsOneWidget);
      expect(find.text('Vị trí của bạn'), findsNothing);
      await tapLabel(tester, 'Đóng');

      await tap(tester, chip('Sạt lở'));
      await tapLabel(tester, 'Chú giải');
      expect(find.text('Sạt lở - Nguy cơ sạt lở (điểm)'), findsOneWidget);
      expect(find.text('Rất thấp'), findsOneWidget);
    });

    testWidgets('Vị trí của tôi: màn giải thích, cho phép thì hiện chấm vị trí và phóng tới; từ chối thì không', (
      tester,
    ) async {
      final env = TestEnv(location: FakeLocation(position: nearKv2));
      env.allowPermission = false;
      await openMap(tester, env);
      await tapLabel(tester, 'Vị trí của tôi');
      expect(env.prompts.single.permission, AppPermission.location);
      expect(scene(tester).user, isNull);

      env.allowPermission = true;
      await tapLabel(tester, 'Vị trí của tôi');
      expect(scene(tester).user, nearKv2);
      final size = tester.getSize(find.byType(PaintedMapCanvas));
      final at = canvas(tester).offsetOf(nearKv2);
      expect(at.dx, closeTo(size.width / 2, 1));
    });

    testWidgets('Xem toàn xã: thấy cả khung xã sau khi phóng to', (tester) async {
      await openMap(tester, TestEnv());
      final p = point(tester, 122);
      await canvas(tester).moveTo(p.position, pointZoom);
      await tester.pumpAndSettle();
      await tapLabel(tester, 'Xem toàn xã');
      final size = tester.getSize(find.byType(PaintedMapCanvas));
      final e = scene(tester).extent;
      final nw = canvas(tester).offsetOf((lat: e.north, lon: e.west));
      final se = canvas(tester).offsetOf((lat: e.south, lon: e.east));
      expect(nw.dx >= 0 && nw.dy >= 0 && se.dx <= size.width && se.dy <= size.height, isTrue);
    });

    testWidgets('mở lại app: giữ lớp, nền, lớp đã tắt và vị trí xem cuối', (tester) async {
      final env = TestEnv();
      env.user.values[UserKey.settings] = {
        'ban_do': {
          'lop': 'sat_lo',
          'nen': 'terrain',
          'an': ['khu-so-tan'],
          'xem': [22.3, 106.15, 14.0],
        },
      };
      await openMap(tester, env);
      expect(tester.widget<AppChip>(find.widgetWithText(AppChip, 'Sạt lở')).selected, isTrue);
      final s = scene(tester);
      expect(s.base, MapBase.terrain);
      expect(s.points.where((p) => p.kind == PointKind.shelter), isEmpty);
      expect(tester.widget<PaintedMapCanvas>(find.byType(PaintedMapCanvas)).args.initialCamera, (
        lat: 22.3,
        lon: 106.15,
        zoom: 14.0,
      ));

      await tester.drag(find.byType(PaintedMapCanvas), const Offset(-60, 0));
      await tester.pumpAndSettle();
      expect((savedMap(env)['xem']! as List)[1] as double, greaterThan(106.15));
    });

    testWidgets('mất mạng: vẽ lớp đã lưu, ẩn lớp dự báo, dải báo kèm giờ đã lưu; có mạng lại thì lớp hiện lại', (
      tester,
    ) async {
      final env = TestEnv()..now = DateTime(2026, 12, 10, 13, 7);
      await openMap(tester, env);
      await tap(tester, chip('Sạt lở'));
      env
        ..api.offline = true
        ..now = testNow.add(const Duration(minutes: 30));
      await pumpApp(tester, env, key: UniqueKey());
      await openTab(tester, 'Bản đồ');
      expect(
        find.text('Không có mạng. Bản đồ nền không tải được. Điểm và ranh giới đã lưu lúc 13:07, 10/12.'),
        findsOneWidget,
      );
      final s = scene(tester);
      expect(s.offline, isTrue);
      expect(s.points, hasLength(185)); // 131 sạt lở, 4 lũ quét (điểm giả), 33 ngập, 17 khu sơ tán
      expect(s.border, isNotEmpty);
      expect(s.grid, isNull);
      expect(find.byType(TimelineBar), findsNothing);
      expect(tester.widget<AppChip>(find.widgetWithText(AppChip, 'Sạt lở')).selected, isFalse);
      await tap(tester, chip('Sạt lở'));
      expect(find.text('Không có mạng. Lớp dự báo tạm ẩn.'), findsOneWidget);
      expect(savedMap(env)['lop'], 'sat_lo'); // vẫn nhớ để bật lại khi có mạng

      env.api.offline = false;
      await tap(tester, find.text('Thử lại'));
      expect(scene(tester).offline, isFalse);
      expect(find.byType(TimelineBar), findsOneWidget);
      expect(find.textContaining('Bản đồ nền không tải được'), findsNothing);
    });

    testWidgets('thiếu khoá Google Maps: không tạo Google Maps, vẽ lớp đã lưu và báo rõ', (tester) async {
      final env = TestEnv()..mapsKey = false;
      await openMap(tester, env);
      expect(find.byType(PaintedMapCanvas), findsOneWidget);
      expect(
        find.text('Chưa cài khoá Google Maps nên không tải được bản đồ nền. Điểm và ranh giới vẫn xem được.'),
        findsOneWidget,
      );
      expect(scene(tester).points, hasLength(185));
    });

    testWidgets('chưa tải được lớp nào (mất mạng lần đầu): dải báo, Thử lại có mạng thì vẽ', (tester) async {
      final env = TestEnv(api: RecordedApi(offline: true));
      await openMap(tester, env);
      expect(find.textContaining('Không có mạng. Bản đồ nền không tải được.'), findsOneWidget);
      expect(scene(tester).points, isEmpty);
    });

    testWidgets('lỗi tải lưới dự báo: thanh thời gian có Thử lại', (tester) async {
      final env = TestEnv(
        api: RecordedApi(overrides: {'/api/ban-do/du-bao/luoi.geojson': const ApiException(ApiErrorKind.server)}),
      );
      await openMap(tester, env);
      await tap(tester, chip('Sạt lở'));
      expect(find.text('Chưa tải được lớp dự báo.'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });

    testWidgets('máy chủ chưa dựng lưới: chip báo "đang được chuẩn bị"', (tester) async {
      final index = jsonDecode(File('test/data/du-bao.json').readAsStringSync()) as Map<String, Object?>;
      final env = TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/ban-do/du-bao': {...index, 'luoi': null},
          },
        ),
      );
      await openMap(tester, env);
      await tap(tester, chip('Sạt lở'));
      expect(find.text('Lớp dự báo đang được chuẩn bị.'), findsOneWidget);
    });

    for (final (name, open) in <(String, Future<void> Function(WidgetTester))>[
      ('thanh thời gian mở rộng', (t) => tapLabel(t, 'Mở rộng thanh thời gian')),
      ('bảng lớp', (t) => tapLabel(t, 'Lớp bản đồ')),
      ('chú giải', (t) => tapLabel(t, 'Chú giải')),
      ('chi tiết điểm', (t) => tapPoint(t, point(t, 122))),
    ]) {
      testWidgets('cỡ chữ 200%: $name không vỡ bố cục', (tester) async {
        await openMap(tester, TestEnv(), scale: 2);
        await tap(tester, chip('Sạt lở'));
        await open(tester);
        expect(tester.takeException(), isNull);
        final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
        if (list.hitTestable().evaluate().isNotEmpty) {
          await tester.drag(list.hitTestable().last, const Offset(0, -600));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('Dữ liệu bản đồ', () {
    test('toạ độ: dấu chấm, dấu phẩy thập phân, gõ ngược kinh độ trước; ngoài phạm vi thì bỏ', () {
      expect(parseCoord('22.33, 106.14'), (lat: 22.33, lon: 106.14));
      expect(parseCoord('22,33; 106,14'), (lat: 22.33, lon: 106.14));
      expect(parseCoord('106.14 22.33'), (lat: 22.33, lon: 106.14));
      expect(parseCoord('200, 300'), isNull);
      expect(parseCoord('taluy'), isNull);
    });

    test('tìm: số hiệu lên đầu, tối đa 12 dòng, không phân biệt dấu', () {
      MapPoint p(int stt, String text) =>
          MapPoint(kind: PointKind.landslide, id: stt, lat: 22.3, lon: 106.1, props: {'stt': stt, 'hien_trang': text});
      final points = [for (var i = 1; i <= 20; i++) p(i, 'Taluy dương số $i'), p(122, 'Nứt đỉnh taluy')];
      final hits = searchMap('#122', points);
      expect((hits.first as PointHit).point.stt, 122);
      expect(searchMap('taluy duong', points), hasLength(searchMaxRows));
      expect(searchMap('NUT DINH', points).map((h) => (h as PointHit).point.stt), [122]);
      expect(searchMap('t', points), isEmpty);
    });

    test('đường dẫn tệp giá trị: giờ theo UTC, ngày và tuần theo ngày ở Việt Nam', () {
      ForecastFrame f(DateTime t) => ForecastFrame.fromJson({'t': t.millisecondsSinceEpoch ~/ 1000, 'v': 'x'});
      expect(
        ForecastIndex.valuesPath(ForecastPeriod.gio, f(DateTime.utc(2026, 12, 10, 7))),
        '/api/ban-do/du-bao/gio/2026121007.json',
      );
      // 00:00 ngày 10/12 ở Việt Nam là 17:00 ngày 9/12 UTC.
      expect(
        ForecastIndex.valuesPath(ForecastPeriod.ngay, f(DateTime.utc(2026, 12, 9, 17))),
        '/api/ban-do/du-bao/ngay/20261210.json',
      );
    });

    test('màu mức lưới: Trung bình, Cao, Rất cao dùng màu điểm; Thấp vàng nhạt, Rất thấp màu riêng; mức mưa giữ màu máy chủ', () {
      final index = ForecastIndex.fromJson(
        jsonDecode(File('test/data/du-bao.json').readAsStringSync()) as Map<String, Object?>,
      );
      for (final key in ['sat_lo', 'lu', 'chay_rung', 'han_han']) {
        for (final level in index.layer(key)!.levels) {
          expect(
            level.color,
            Pending.gridLevelExtra[level.label] ?? Pending.pointRisk[level.label]?.color,
            reason: '$key ${level.label}',
          );
        }
      }
      expect(index.layer('mua')!.levels.first.color, const Color(0xFFBAE6FD));
      final satLo = index.layer('sat_lo')!;
      expect(satLo.levelOf(3.5)!.color, const Color(0xFFFDE68A)); // Thấp
      expect(satLo.levelOf(5)!.color, Pending.pointRisk['Trung bình']!.color);
      expect(satLo.levelOf(2)!.color, const Color(0xFFDCFCE7)); // Rất thấp
    });

    test('mức của lớp: cận dưới thuộc mức, cận trên sang mức sau; dưới mức thấp nhất thì không tô', () {
      final index = ForecastIndex.fromJson(
        jsonDecode(File('test/data/du-bao.json').readAsStringSync()) as Map<String, Object?>,
      );
      final satLo = index.layer('sat_lo')!;
      expect(satLo.levelOf(2.9)?.label, 'Rất thấp');
      expect(satLo.levelOf(4.5)?.label, 'Trung bình');
      expect(satLo.levelOf(9)?.label, 'Rất cao');
      expect(index.layer('mua')!.levelOf(0.2), isNull);
      expect(satLo.levelOf(null), isNull);
      expect(index.frames[ForecastPeriod.gio], hasLength(241));
      expect(index.frameAt(satLo, DateTime(2026, 12, 10, 14, 15)), index.frameAt(satLo, DateTime(2026, 12, 10, 14)));
    });

    test('lưới: đọc geojson, giữ toạ độ góc chính xác dưới 1 m', () {
      final grid = ForecastGrid.fromGeojson(fakeGrid());
      expect(grid.length, (fakeGrid()['features']! as List).length);
      expect(grid.west, closeTo(106.113584, 1e-9));
      expect(grid.west + grid.corners[2], closeTo(106.113584, 1e-6));
      expect(grid.south + grid.corners[3], closeTo(22.248206 + 0.004, 1e-6));
    });

    test('giá trị: null thành ô trống; lớp không có trong tệp thì null', () {
      final v = parseValues({
        'lop': {
          'sat_lo': [29, null, 75],
        },
      }, 'sat_lo')!;
      expect(v, [29, noValue, 75]);
      expect(parseValues({'lop': <String, Object?>{}}, 'lu'), isNull);
    });

    test('bộ nhớ giá trị: giữ tối đa [capacity] mốc, mốc cũ nhất bị bỏ; lỗi mạng thì lần sau tải lại', () async {
      final api = RecordedApi();
      final index = ForecastIndex.fromJson((await api.get('/api/ban-do/du-bao'))! as Map<String, Object?>);
      final layer = index.layer('sat_lo')!;
      final frames = index.framesOf(layer);
      final values = ForecastValues(api, capacity: 2);
      await values.load(layer, frames[0]);
      await values.load(layer, frames[1]);
      await values.load(layer, frames[0]); // dùng lại: lên cuối hàng
      await values.load(layer, frames[2]); // bỏ frames[1]
      expect(values.has(layer, frames[0]), isTrue);
      expect(values.has(layer, frames[1]), isFalse);
      expect(api.calls.where((c) => c.contains('/gio/')), hasLength(3));

      api.offline = true;
      await expectLater(values.load(layer, frames[3]), throwsA(isA<ApiException>()));
      api.offline = false;
      expect(await values.load(layer, frames[3]), isNotNull);
    });

    test('lưu cài đặt bản đồ: đọc lại đúng, dữ liệu lạ thì về mặc định', () {
      const prefs = MapPrefs(
        layer: 'lu',
        base: MapBase.terrain,
        layers: {'diem-ngap': false, 'dan-cu': true},
        camera: (lat: 22.3, lon: 106.1, zoom: 13),
      );
      final back = MapPrefs.fromJson(jsonDecode(jsonEncode(prefs.toJson())));
      expect((back.layer, back.base, back.camera), (prefs.layer, prefs.base, prefs.camera));
      expect(back.layers, prefs.layers);
      // Lớp người dùng chưa đụng tới theo mặc định của máy chủ.
      expect(back.shows('diem-ngap', defaultOn: true), isFalse);
      expect(back.shows('dan-cu', defaultOn: false), isTrue);
      expect(back.shows('diem-lu-quet', defaultOn: true), isTrue);
      expect(back.shows('lop-moi', defaultOn: false), isFalse);
      // Bản lưu cũ chỉ có danh sách lớp đã tắt ("an").
      final old = MapPrefs.fromJson({
        'an': ['diem-ngap'],
      });
      expect(old.layers, {'diem-ngap': false});
      final odd = MapPrefs.fromJson({
        'nen': 'mars',
        'an': [1],
        'xem': ['a'],
      });
      expect((odd.base, odd.camera), (MapBase.road, null));
      expect(odd.layers, isEmpty);
    });
  });

  group('Lớp đối tượng theo /api/ban-do/lop', () {
    Map<String, Object?> lop() => jsonDecode(File('test/data/lop.json').readAsStringSync()) as Map<String, Object?>;

    /// Danh sách lớp của máy chủ với [extra] thêm vào cuối và lớp [counts] đổi số đối tượng.
    Map<String, Object?> lopWith({List<Map<String, Object?>> extra = const [], Map<String, int> counts = const {}}) {
      final j = lop();
      return {
        ...j,
        'layers': [
          for (final l in (j['layers']! as List).cast<Map<String, Object?>>())
            {...l, 'count': ?counts[l['key']] ?? l['count']},
          ...extra,
        ],
      };
    }

    test('đọc danh sách lớp thật: tên, nhóm, bật mặc định, kiểu vẽ', () {
      final index = MapIndex.fromJson(lop());
      final geo = {for (final l in index.geojsonLayers) l.key: l};
      expect(geo.keys, ['ranh-gioi', 'xom', 'dan-cu', 'diem-sat-lo', 'diem-lu-quet', 'diem-ngap', 'khu-so-tan']);
      expect(geo['xom']!.label, 'Ranh giới thôn');
      expect(geo['dan-cu']!.visible, isFalse);
      expect(geo['diem-lu-quet']!.visible, isTrue);
      expect(geo['diem-lu-quet']!.empty, isTrue);
      expect(geo['diem-lu-quet']!.style.shape, 'triangle');
      expect(geo['dan-cu']!.style.geometry, 'dot');
      expect(geo['dan-cu']!.style.colorOf(null), const Color(0xFFDB2777));
      expect(geo['diem-sat-lo']!.style.colorOf({'muc_do_nguy_co': 'cao'}), const Color(0xFFDB2777));
      expect(geo['diem-sat-lo']!.fields['muc_do_nguy_co'], 'Mức độ nguy cơ');
      expect(index.layers.where((l) => l.format == 'mvt'), hasLength(7));
      expect(parseCssColor('rgba(51,65,85,0.06)')!.a, closeTo(0.06, 0.01));
    });

    testWidgets('thẻ Nền: lớp theo nhóm và tên của máy chủ; Dân cư tắt mặc định, bật thì vẽ chấm và có chú giải', (
      tester,
    ) async {
      final env = TestEnv();
      await openMap(tester, env);
      expect(scene(tester).overlays, isEmpty, reason: 'dân cư tắt mặc định');
      await tapLabel(tester, 'Lớp bản đồ');
      await tap(tester, inSheet('Nền'));
      for (final t in [
        'Hành chính',
        'Điểm nguy cơ',
        'Ứng phó',
        'Ranh giới xã',
        'Ranh giới thôn',
        'Dân cư',
        'Điểm nguy cơ sạt lở',
        'Điểm nguy cơ lũ quét',
        'Điểm ngập',
        'Khu sơ tán',
      ]) {
        await tester.ensureVisible(inSheet(t));
        expect(inSheet(t), findsOneWidget, reason: t);
      }
      expect(inSheet('Độ dốc'), findsNothing, reason: 'lớp mvt chưa làm');
      expect(inSheet('Chưa có dữ liệu'), findsOneWidget, reason: 'lũ quét chưa có điểm');
      await tester.ensureVisible(inSheet('Dân cư'));
      await tap(tester, inSheet('Dân cư'));
      expect(savedMap(env)['bat'], ['dan-cu']);
      Navigator.of(tester.element(find.byType(LayerSheet))).pop();
      await tester.pumpAndSettle();
      final dots = scene(tester).overlays.single;
      expect(dots.meta.key, 'dan-cu');
      expect(dots.dots, isTrue);
      expect(dots.features, hasLength(980));
      await tapLabel(tester, 'Chú giải');
      expect(find.text('Dân cư'), findsWidgets);
    });

    testWidgets('máy chủ thêm lớp geojson mới: app tự có trong bảng lớp, vẽ theo kiểu máy chủ, chạm xem thông tin', (
      tester,
    ) async {
      final extra = {
        'key': 'cot-dien',
        'label': 'Cột điện hư hỏng',
        'group': 'Hạ tầng',
        'format': 'geojson',
        'visible': true,
        'version': 'v1',
        'count': 1,
        'fields': {'ten': 'Tên', 'tinh_trang': 'Tình trạng'},
        'label_field': 'ten',
        'style': {
          'geometry': 'point',
          'type': 'category',
          'field': 'tinh_trang',
          'shape': 'square',
          'classes': [
            {'value': 'nghieng', 'label': 'Nghiêng', 'color': '#ea580c'},
          ],
        },
      };
      final env = TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/ban-do/lop': lopWith(extra: [extra]),
            '/api/ban-do/lop/cot-dien.geojson': {
              'type': 'FeatureCollection',
              'features': [
                {
                  'type': 'Feature',
                  'geometry': {
                    'type': 'Point',
                    'coordinates': [106.17, 22.31],
                  },
                  'properties': {'id': 1, 'ten': 'Cột 12 đường liên thôn', 'tinh_trang': 'nghieng'},
                },
              ],
            },
          },
        ),
      );
      await openMap(tester, env);
      final layer = scene(tester).overlays.single;
      expect(layer.meta.label, 'Cột điện hư hỏng');
      expect(layer.meta.style.colorOf(layer.features.single.props), const Color(0xFFEA580C));

      await canvas(tester).moveTo((lat: 22.31, lon: 106.17), pointZoom);
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getTopLeft(find.byType(PaintedMapCanvas)) + canvas(tester).offsetOf((lat: 22.31, lon: 106.17)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cột 12 đường liên thôn'), findsOneWidget);
      expect(find.text('Tình trạng'), findsOneWidget);
      expect(find.text('nghieng'), findsOneWidget);
      await tapLabel(tester, 'Đóng');

      await tapLabel(tester, 'Lớp bản đồ');
      await tap(tester, inSheet('Nền'));
      await tester.ensureVisible(inSheet('Hạ tầng'));
      expect(inSheet('Hạ tầng'), findsOneWidget);
      await tester.ensureVisible(inSheet('Cột điện hư hỏng'));
      await tap(tester, inSheet('Cột điện hư hỏng'));
      expect(scene(tester).overlays, isEmpty);
    });

    testWidgets('điểm lũ quét: ghim tam giác, chi tiết điểm, tìm kiếm, chú giải khi lớp có điểm', (tester) async {
      final env = TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/ban-do/lop': lopWith(counts: {'diem-lu-quet': 4}),
          },
        ),
      );
      await openMap(tester, env);
      final flash = scene(tester).points.where((p) => p.kind == PointKind.flashFlood).toList();
      expect(flash, hasLength(4));
      expect(pointShapeOf(PointKind.flashFlood.layer), 'triangle');
      expect(pointShapeOf(PointKind.flood.layer), 'diamond');

      await tapPoint(tester, point(tester, 2, PointKind.flashFlood));
      expect(find.text('Điểm lũ quét #2'), findsOneWidget);
      expect(find.text('Mức nguy cơ: Rất cao'), findsOneWidget);
      Navigator.of(tester.element(find.text('Điểm lũ quét #2'))).pop();
      await tester.pumpAndSettle();

      final hits = searchMap('điểm giả 3', scene(tester).points);
      expect(hits.whereType<PointHit>().single.point.title, 'Điểm lũ quét #3');

      await tapLabel(tester, 'Chú giải');
      expect(find.text('Điểm lũ quét (tam giác)'), findsOneWidget);
    });
  });

  group('Bản đồ: giá trị ô lưới, thời tiết hiện tại, tìm thôn, chi tiết điểm', () {
    /// Tâm của ô [i].
    LatLon cellCenter(ForecastGrid g, int i) {
      final c = g.corners, o = i * 8;
      var (x, y) = (0.0, 0.0);
      for (var k = 0; k < 4; k++) {
        x += c[o + k * 2];
        y += c[o + k * 2 + 1];
      }
      return (lat: g.south + y / 4, lon: g.west + x / 4);
    }

    /// Chỗ cách mọi điểm trên bản đồ hơn [meters] mét (chạm không trúng ghim).
    bool farFromPoints(WidgetTester tester, LatLon p, {double meters = 80}) =>
        scene(tester).points.every((q) => distanceMeters(p.lat, p.lon, q.lat, q.lon) > meters);

    Future<void> tapAtPosition(WidgetTester tester, LatLon p) async {
      await canvas(tester).moveTo(p, pointZoom);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(find.byType(PaintedMapCanvas)) + canvas(tester).offsetOf(p));
      await tester.pumpAndSettle();
    }

    test('ô lưới chứa một toạ độ; ngoài lưới là -1', () {
      final g = ForecastGrid(
        106.0,
        22.0,
        Float32List.fromList([0, 0, 0.01, 0, 0.01, 0.01, 0, 0.01, 0.01, 0, 0.02, 0, 0.02, 0.01, 0.01, 0.01]),
      );
      expect(g.cellAt((lat: 22.005, lon: 106.005)), 0);
      expect(g.cellAt((lat: 22.005, lon: 106.015)), 1);
      expect(g.cellAt((lat: 22.02, lon: 106.005)), -1);
    });

    testWidgets(
      'bật lớp lưới, chạm chỗ trống: thẻ giá trị của ô (mức, giờ đang xem, thôn); chạm ghim vẫn mở chi tiết',
      (tester) async {
        await openMap(tester, TestEnv());
        await tap(tester, chip('Sạt lở'));
        final grid = scene(tester).grid!;
        // Ô có mức và cách xa mọi ghim.
        final i = [
          for (var i = 0; i < grid.grid.length; i += 37)
            if (grid.layer.levelOf(cellValue(grid.values, i, grid.layer)) != null &&
                farFromPoints(tester, cellCenter(grid.grid, i)))
              i,
        ].first;
        final at = cellCenter(grid.grid, i);
        await tapAtPosition(tester, at);
        expect(scene(tester).probe, isNotNull);
        final level = grid.layer.levelOf(cellValue(grid.values, i, grid.layer))!;
        expect(find.text('Sạt lở: ${level.label}'), findsOneWidget);
        final xom = jsonDecode(File('test/data/xom.geojson').readAsStringSync()) as Map<String, Object?>;
        expect(find.textContaining('14:00 hôm nay, 10/12 · Thôn ${hamletNameAt(xom, at)}'), findsOneWidget);
        await tapLabel(tester, 'Đóng giá trị ô');
        expect(find.textContaining('Sạt lở: '), findsNothing);
        expect(scene(tester).probe, isNull);

        // Chạm trúng ghim: mở chi tiết điểm, không hiện thẻ giá trị.
        await tapPoint(tester, point(tester, 122));
        expect(find.text('Điểm sạt lở #122'), findsOneWidget);
        expect(find.textContaining('Sạt lở: '), findsNothing);
      },
    );

    testWidgets('lớp đầu vào: thẻ giá trị là số kèm đơn vị; chưa bật lớp lưới thì chạm bản đồ không hiện gì', (
      tester,
    ) async {
      await openMap(tester, TestEnv());
      final empty = (lat: 22.30, lon: 106.20);
      await tapAtPosition(tester, empty);
      expect(scene(tester).probe, isNull);

      await tapLabel(tester, 'Lớp bản đồ');
      await tap(tester, inSheet('Đầu vào'));
      await tap(tester, inSheet('Nhiệt độ'));
      final grid = scene(tester).grid!;
      final i = [
        for (var i = 0; i < grid.grid.length; i += 37)
          if (cellValue(grid.values, i, grid.layer) != null && farFromPoints(tester, cellCenter(grid.grid, i))) i,
      ].first;
      await tapAtPosition(tester, cellCenter(grid.grid, i));
      expect(find.text('Nhiệt độ: ${fmtNum(cellValue(grid.values, i, grid.layer)!)} °C'), findsOneWidget);
    });

    testWidgets('Thời tiết hiện tại: bật mặc định, icon và nhiệt độ tại 9 điểm; chạm mở màn Thời tiết của điểm đó', (
      tester,
    ) async {
      final env = TestEnv();
      await openMap(tester, env);
      final pins = scene(tester).weather;
      expect(pins.map((p) => p.name), contains('Thôn Bản Cằm'));
      expect(pins, hasLength(9));
      final pin = pins.firstWhere((p) => farFromPoints(tester, p.position, meters: 60));
      final report = jsonDecode(File('test/data/thoi_tiet.json').readAsStringSync()) as Map<String, Object?>;
      final id = (report['diem']! as List).cast<Map<String, Object?>>().firstWhere((d) => d['ten'] == pin.name)['id'];

      await tapAtPosition(tester, pin.position);
      expect((env.user.values[UserKey.settings]! as Map)['diem_thoi_tiet'], id);
      expect(find.text('Bây giờ · ${pin.name}'), findsOneWidget);

      await openTab(tester, 'Bản đồ');
      await tapLabel(tester, 'Lớp bản đồ');
      await tap(tester, inSheet('Nền'));
      await tap(tester, inSheet('Thời tiết hiện tại'));
      expect(scene(tester).weather, isEmpty);
      expect(savedMap(env)['an'], ['thoi-tiet']);
    });

    testWidgets('tìm tên thôn (không dấu, có hoặc không "Thôn"): chọn thì bản đồ vừa khung bao của thôn', (
      tester,
    ) async {
      final xom = jsonDecode(File('test/data/xom.geojson').readAsStringSync()) as Map<String, Object?>;
      final hamlets = hamletsOf(xom);
      expect(hamlets, hasLength(9));
      for (final q in ['ban cam', 'Thôn Bản Cằm', 'BẢN CẰM']) {
        final hits = searchMap(q, const [], hamlets: hamlets);
        expect(hits.whereType<HamletHit>().single.name, 'Bản Cằm', reason: q);
      }

      final env = TestEnv();
      env.user.values[UserKey.settings] = {
        'ban_do': {
          'an': ['xom'],
        },
      };
      await openMap(tester, env);
      await tapLabel(tester, 'Tìm kiếm');
      await tester.enterText(find.byType(TextField).hitTestable(), 'ban cam');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Thôn Bản Cằm'));
      final b = hamlets.firstWhere((h) => h.name == 'Bản Cằm').bounds;
      final box = Offset.zero & tester.getSize(find.byType(PaintedMapCanvas));
      for (final corner in [(lat: b.south, lon: b.west), (lat: b.north, lon: b.east)]) {
        expect(box.contains(canvas(tester).offsetOf(corner)), isTrue, reason: 'thấy cả thôn');
      }
      expect(scene(tester).hamlets, isNotEmpty, reason: 'bật lại lớp ranh giới thôn');
    });

    testWidgets('chi tiết điểm: Sao chép toạ độ; không dùng cờ ngoài ranh giới xã; điểm ngập không có mức', (
      tester,
    ) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await openMap(tester, TestEnv());

      final flagged = point(tester, 16);
      expect(flagged.props['ngoai_ranh_gioi'], isTrue);
      await tapPoint(tester, flagged);
      expect(find.textContaining('ngoài ranh giới'), findsNothing);
      const fields = {'ngoai_ranh_gioi': 'Nằm ngoài ranh giới xã', 'tinh_trang': 'Tình trạng'};
      expect(featureRows({'ngoai_ranh_gioi': true, 'tinh_trang': 'Tốt'}, fields), [('Tình trạng', 'Tốt')]);
      await tester.scrollUntilVisible(
        find.text('Sao chép toạ độ'),
        200,
        scrollable: find.descendant(of: find.byType(PointDetail), matching: find.byType(Scrollable)).first,
      );
      await tap(tester, find.text('Sao chép toạ độ'));
      expect(copied, [coordText(flagged.position)]);
      expect(find.text('Đã sao chép toạ độ.'), findsOneWidget);
      Navigator.of(tester.element(find.byType(PointDetail))).pop();
      await tester.pumpAndSettle();

      final flood = point(tester, 132, PointKind.flood);
      expect(flood.level, isNull, reason: 'dữ liệu thật không có mức cho điểm ngập');
      await tapPoint(tester, flood);
      expect(find.textContaining('Mức nguy cơ'), findsNothing);
    });
  });
}

/// Phiên bản tệp giá trị của mốc [t] trong test/data/du-bao.json.
String _version(DateTime t) {
  final index = jsonDecode(File('test/data/du-bao.json').readAsStringSync()) as Map<String, Object?>;
  final frames = (index['thoi_diem']! as Map)['gio'] as List;
  return (frames.firstWhere((f) => (f as Map)['t'] == t.millisecondsSinceEpoch ~/ 1000) as Map)['v'] as String;
}
