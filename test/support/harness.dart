import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/app.dart';
import 'package:pcttcuongloi/core/data/cached_loader.dart';
import 'package:pcttcuongloi/core/data/providers.dart';
import 'package:pcttcuongloi/core/network/fixture_json_api.dart';
import 'package:pcttcuongloi/core/theme/tokens.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/platform/alarm.dart';
import 'package:pcttcuongloi/core/platform/share.dart';
import 'package:pcttcuongloi/core/platform/speech.dart';
import 'package:pcttcuongloi/features/reports/data/report_photos.dart';
import 'package:pcttcuongloi/features/onboarding/presentation/onboarding_page.dart';
import 'package:pcttcuongloi/features/permissions/permission_page.dart';
import 'package:pcttcuongloi/features/map/data/map_prefs.dart';
import 'package:pcttcuongloi/features/map/presentation/map_canvas.dart';
import 'package:pcttcuongloi/features/map/presentation/painted_map_canvas.dart';

import 'fakes.dart';

/// Phông thật (Be Vietnam Pro và icon Lucide): phông mặc định của flutter_test vẽ mỗi chữ thành ô vuông.
Future<void> loadFonts() async {
  final be = FontLoader('BeVietnamPro');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    be.addFont(File('assets/fonts/BeVietnamPro-$w.ttf').readAsBytes().then(ByteData.sublistView));
  }
  await be.load();

  final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, Object?>;
  final lucide = (config['packages']! as List).cast<Map<String, Object?>>().firstWhere(
    (p) => p['name'] == 'lucide_icons_flutter',
  );
  final root = Uri.parse(lucide['rootUri']! as String);
  final dir = root.isAbsolute ? root.toFilePath() : File('.dart_tool/${root.path}').absolute.path;
  final icons = FontLoader('packages/lucide_icons_flutter/Lucide')
    ..addFont(File('$dir/assets/lucide.ttf').readAsBytes().then(ByteData.sublistView));
  await icons.load();
}

/// Máy 360 × [height] dp, thanh trạng thái 24 và thanh 3 nút Android 48.
void phone(WidgetTester tester, {double height = 720, double dpr = 3, double scale = 1}) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = Size(360 * dpr, height * dpr);
  tester.view.padding = tester.view.viewPadding = FakeViewPadding(top: 24 * dpr, bottom: 48 * dpr);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Giờ "bây giờ" của bộ nhớ đệm trong test: 15 phút sau lần ghi dữ liệu thời tiết mẫu.
DateTime testNow = DateTime(2026, 12, 10, 14, 15);

/// Môi trường của app trong test, giữ qua nhiều lần pump (ví dụ ghi bộ nhớ đệm rồi tắt mạng).
class TestEnv {
  TestEnv({RecordedApi? api, FakeLocation? location})
    : api = api ?? RecordedApi(),
      location = location ?? FakeLocation();

  final RecordedApi api;
  final FakeLocation location;
  final cache = MemoryCache();
  final user = MemoryUserStore();
  final speaker = FakeSpeaker();
  final alarm = FakeAlarm();
  final photos = FakePhotos();

  /// Chữ đã gửi qua bảng chia sẻ.
  final shared = <String>[];

  /// Màn giải thích quyền giả: ghi lại lần hỏi, trả lời theo [allowPermission].
  /// [realPermissionPage]: dùng màn thật để test chính màn đó.
  final prompts = <({AppPermission permission, bool blocked})>[];
  bool allowPermission = true;
  bool realPermissionPage = false;

  /// Máy chưa qua lần mở đầu.
  bool firstRun = false;

  /// Bản build có khoá Google Maps. Test vẽ bản đồ bằng nền vẽ tay ([PaintedMapCanvas]) vì Google Maps
  /// không chạy trong test; [mapsKey] = false thì dùng lớp vẽ thật để kiểm tra nhánh thiếu khoá.
  bool mapsKey = true;
  DateTime now = testNow;

  /// Bản thử nghiệm (DU_LIEU_GIA=true): có dải vàng trên đầu.
  bool demo = false;

  Widget app({Key? key}) => ProviderScope(
    key: key,
    overrides: [
      appDirProvider.overrideWithValue(Directory.systemTemp),
      userStoreProvider.overrideWithValue(user),
      locationServiceProvider.overrideWithValue(location),
      speakerProvider.overrideWithValue(speaker),
      alarmProvider.overrideWithValue(alarm),
      reportPhotosProvider.overrideWithValue(photos),
      clockProvider.overrideWithValue(() => now),
      shareTextProvider.overrideWithValue((text, {subject}) async => shared.add(text)),
      firstRunProvider.overrideWithValue(firstRun),
      demoBuildProvider.overrideWithValue(demo),
      if (!realPermissionPage)
        permissionPromptProvider.overrideWithValue((permission, {required blocked}) async {
          prompts.add((permission: permission, blocked: blocked));
          return allowPermission;
        }),
      jsonApiProvider.overrideWithValue(api),
      jsonCacheProvider.overrideWithValue(cache),
      mapsKeyProvider.overrideWith((ref) async => mapsKey),
      if (mapsKey) mapCanvasProvider.overrideWithValue((args) => PaintedMapCanvas(args: args)),
      cachedLoaderProvider.overrideWithValue(CachedLoader(api: api, cache: cache, dropSamples: !demo, now: () => now)),
    ],
    retry: (_, _) => null,
    child: const App(),
  );
}

/// Mở app, chờ dữ liệu và ảnh nền tải xong.
Future<void> pumpApp(WidgetTester tester, TestEnv env, {Key? key}) async {
  await tester.pumpWidget(env.app(key: key));
  await tester.pumpAndSettle();
  await precacheWeatherImages(tester);
}

/// Ảnh asset giải mã ngoài fake async, không thì ảnh nền thẻ thời tiết và logo xã trống trong ảnh golden.
Future<void> precacheWeatherImages(WidgetTester tester) async {
  final context = tester.element(find.byType(App));
  await tester.runAsync(() async {
    for (final n in ['nang', 'may', 'mua']) {
      await precacheImage(AssetImage('assets/images/weather/$n.webp'), context);
    }
    await precacheImage(const AssetImage(Pending.communeLogoAsset), context);
  });
  await tester.pumpAndSettle();
}

/// Kéo cao khung máy cho vừa toàn bộ nội dung cuộn dọc (giống ảnh thiết kế dài).
/// Kéo dư rồi cắt lại: chiều cao của danh sách lười chỉ là ước lượng cho tới khi dựng hết.
Future<void> growToContent(WidgetTester tester) async {
  const tall = 20000.0;
  final dpr = tester.view.devicePixelRatio;
  final width = tester.view.physicalSize.width;
  tester.view.physicalSize = Size(width, tall * dpr);
  await tester.pumpAndSettle();
  final viewport = tester.renderObject<RenderViewport>(
    find.descendant(of: mainList(), matching: find.byType(Viewport)).first,
  );
  var content = 0.0;
  for (var c = viewport.firstChild; c != null; c = viewport.childAfter(c)) {
    content += c.geometry!.scrollExtent;
  }
  tester.view.physicalSize = Size(width, (tall - (viewport.size.height - content)) * dpr);
  await tester.pumpAndSettle();
}

/// Trang chủ khi không có bản tin, tình hình cấp 0 (ảnh thiết kế 02).
/// Trang chủ khi xã bình thường: không có bản tin, cấp 0, không khu vực nào có cấp (`risk` null).
Map<String, Object?> calmHome() => {
  'bay_gio': '2026-12-10T15:02:10+07:00',
  'canh_bao': <Object>[],
  'danh_gia_luc': '2026-12-10T15:00:00+07:00',
  'tinh_hinh': {
    'cap': {'sat_lo': 0, 'ngap': 0},
    'rain': {'ten': 'Thôn Hoa Lư', 'mm': 0},
    'gust': {'ten': 'Thôn Nà Chè', 'kmh': 18},
    'risk': null,
  },
  'so_lieu': {'sat_lo': 131, 'lu_quet': 4, 'ngap': 9, 'so_tan': 6},
};

/// Danh sách dọc đang hiện trên màn hình (các tab khác vẫn dựng nhưng ẩn).
Finder mainList() =>
    find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable().first;

/// Cuộn tới [f] rồi đặt nó giữa màn, tránh header và thanh tab.
Future<void> scrollTo(WidgetTester tester, Finder f, {double step = 300}) async {
  await tester.scrollUntilVisible(f, step, scrollable: mainList());
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
  await tester.pumpAndSettle();
}

/// Kéo hết danh sách ở cỡ chữ lớn, báo lỗi ngay khi có tràn bố cục.
Future<void> scrollThrough(WidgetTester tester, {int times = 16}) async {
  for (var i = 0; i < times; i++) {
    await tester.drag(mainList(), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

/// Ngoài xã (TP Thái Nguyên).
const outsideCommune = (lat: 21.5928, lon: 105.8442);

/// Chỗ điểm thời tiết cũ "Khu vực 2" (nay nằm trong thôn Vũ Loan).
const nearKv2 = (lat: 22.33178, lon: 106.14581);

/// Mở một tab theo nhãn trên thanh tab.
Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(AppTabBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}

/// Ghi sẵn bài [slug] vào bộ nhớ đệm như đã mở (bài cẩm nang đọc được khi mất mạng).
Future<void> saveArticle(TestEnv env, String slug) async => env.cache.write(
  '/api/tin-tuc/$slug',
  await FixtureJsonApi(now: () => env.now).get('/api/tin-tuc/$slug'),
  savedAt: env.now,
);

/// "Phản ánh của tôi" như đã gửi 4 phản ánh trong dữ liệu giả: mã, giờ máy chủ nhận, loại.
List<Map<String, Object?>> fixtureSentReports() => [
  for (final j in (jsonDecode(File('assets/fixtures/phan_anh.json').readAsStringSync()) as Map)['items'] as List)
    {
      'ma': j['ma'],
      'gui_luc': j['gui_luc'],
      'loai': {'khoa': j['loai'], 'ten': j['loai_nhan']},
    },
];
