// Ảnh golden so với ảnh thiết kế trong docs/design/2-man-hinh (rộng 360, tỉ lệ 1×).
// Ảnh "dài" kéo cao khung máy cho vừa nội dung, giống ảnh thiết kế; ảnh trạng thái giữ khung 360 × 720.
// Tạo lại: flutter test test/golden_test.dart --update-goldens
@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/app.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:go_router/go_router.dart';
import 'package:pcttcuongloi/core/network/json_api.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/core/widgets/app_button.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/features/map/domain/map_point.dart';
import 'package:pcttcuongloi/features/map/presentation/map_canvas.dart';
import 'package:pcttcuongloi/features/map/presentation/point_sheet.dart';
import 'package:pcttcuongloi/features/map/domain/shelters.dart';
import 'package:pcttcuongloi/features/map/domain/forecast.dart';
import 'package:pcttcuongloi/features/map/presentation/painted_map_canvas.dart';
import 'package:pcttcuongloi/features/permissions/permission_page.dart';
import 'package:pcttcuongloi/features/reports/domain/report.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/features/warnings/presentation/warning_card.dart';

import 'support/danger_fakes.dart';
import 'support/fakes.dart';
import 'support/harness.dart';

/// Như testWidgets nhưng vẽ bóng thật (flutter_test mặc định vẽ bóng thành khối cứng).
/// Trả biến về trong thân test vì framework kiểm tra nó trước tearDown.
void golden(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

Future<void> shot(String name) => expectLater(find.byType(App), matchesGoldenFile('goldens/$name.png'));

Future<void> openWeather(WidgetTester tester) async {
  await tester.tap(find.descendant(of: find.byType(AppTabBar), matching: find.text('Thời tiết')));
  await tester.pumpAndSettle();
}

/// Ghi bộ nhớ đệm lúc 13:07 rồi mở lại app khi mất mạng lúc 14:15.
Future<TestEnv> offlineWithOldData(WidgetTester tester) async {
  final env = TestEnv()..now = DateTime(2026, 12, 10, 13, 7);
  await pumpApp(tester, env);
  env
    ..api.offline = true
    ..now = testNow;
  await pumpApp(tester, env, key: UniqueKey());
  return env;
}

/// Khung xương có hiệu ứng lặp nên không chờ "settle" được.
Future<void> pumpLoading(WidgetTester tester, TestEnv env) async {
  await tester.pumpWidget(env.app());
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(loadFonts);

  group('Trang chủ', () {
    golden('01 có cảnh báo cấp 2, đã có vị trí', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(
        tester,
        TestEnv(
          location: FakeLocation(state: LocationAccess.granted, position: nearKv2),
        ),
      );
      await growToContent(tester);
      await shot('home_01_cap2');
    });

    golden('02 không có cảnh báo, cấp 0', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv(api: RecordedApi(overrides: {'/api/trang-chu': calmHome()})));
      await growToContent(tester);
      await shot('home_02_cap0');
    });

    golden('03 mất mạng, dữ liệu cũ', (tester) async {
      phone(tester, dpr: 1);
      await offlineWithOldData(tester);
      await growToContent(tester);
      await shot('home_03_offline');
    });

    golden('04 cỡ chữ 200%, phần trên', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv());
      await shot('home_04_chu200');
    });

    golden('05 bảng Gọi khẩn cấp', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await tester.tap(find.bySemanticsLabel('Gọi khẩn cấp'));
      await tester.pumpAndSettle();
      await shot('home_05_khan_cap');
    });

    golden('đang tải', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv()..api.hang = true;
      await pumpLoading(tester, env);
      await shot('home_dang_tai');
      env.api.release();
      await tester.pumpAndSettle();
    });

    golden('lỗi, chưa có dữ liệu', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv()..api.offline = true);
      await shot('home_loi');
    });
  });

  group('Thời tiết', () {
    golden('06 Toàn xã, 24 giờ, lời nhắc rét', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await openWeather(tester);
      await growToContent(tester);
      await shot('weather_06_toan_xa');
    });

    for (final (scale, name) in [(1.0, 'weather_mua_nhieu'), (1.3, 'weather_mua_nhieu_chu130')]) {
      golden('mưa nhiều chữ số, cỡ chữ $scale', (tester) async {
        phone(tester, dpr: 1, scale: scale);
        await pumpApp(tester, TestEnv(api: RecordedApi(overrides: {'/api/thoi-tiet': wetWeather()})));
        await openWeather(tester);
        await growToContent(tester);
        await shot(name);
      });
    }

    golden('mất mạng, dữ liệu cũ', (tester) async {
      phone(tester, dpr: 1);
      await offlineWithOldData(tester);
      await openWeather(tester);
      await shot('weather_offline');
    });

    golden('cỡ chữ 200%', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv());
      await openWeather(tester);
      await shot('weather_chu200');
    });

    golden('đang tải', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv()..api.hang = true;
      await pumpLoading(tester, env);
      await tester.tap(find.descendant(of: find.byType(AppTabBar), matching: find.text('Thời tiết')));
      await tester.pump(const Duration(milliseconds: 300));
      await shot('weather_dang_tai');
      env.api.release();
      // Provider của tab ẩn bị tạm dừng: quay lại Trang chủ cho các lần tải kết thúc trước khi gỡ app.
      await tester.tap(find.descendant(of: find.byType(AppTabBar), matching: find.text('Trang chủ')));
      await tester.pumpAndSettle();
    });

    golden('lỗi, chưa có dữ liệu', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv()..api.offline = true);
      await openWeather(tester);
      await shot('weather_loi');
    });
  });

  group('Tin và cảnh báo', () {
    Future<void> tapWarning(WidgetTester tester, int id) async {
      final card = find.byWidgetPredicate((w) => w is WarningCard && w.warning.id == id);
      await scrollTo(tester, card);
      await tester.tap(card);
      await tester.pumpAndSettle();
    }

    golden('07 Tất cả', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await openTab(tester, 'Tin');
      await growToContent(tester);
      await shot('news_07_tat_ca');
    });

    golden('08 Chỉ đạo trống', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(
        tester,
        TestEnv(
          api: RecordedApi(
            overrides: {
              '/api/tin-tuc': {'items': <Object>[], 'trang': 1, 'so_trang': 1, 'tong': 0},
            },
          ),
        ),
      );
      await openTab(tester, 'Tin');
      await tester.ensureVisible(find.widgetWithText(AppChip, 'Chỉ đạo, điều hành'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppChip, 'Chỉ đạo, điều hành'));
      await tester.pumpAndSettle();
      await shot('news_08_chi_dao_trong');
    });

    golden('09 Chi tiết tin có tệp PDF', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await openTab(tester, 'Tin');
      final title = find.text('Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi');
      await scrollTo(tester, title);
      await tester.tap(title);
      await tester.pumpAndSettle();
      await growToContent(tester);
      await shot('article_09_pdf');
    });

    golden('10 Bản tin đang hiệu lực, khu vực của bạn', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv();
      // Thôn Nà Tâng có trong bản tin mưa lớn (Thôn Bản Cằm, Nà Tâng, Nà Chè).
      await env.user.write(UserKey.hamlet, 'Nà Tâng');
      await pumpApp(tester, env);
      await openTab(tester, 'Tin');
      await tapWarning(tester, 11);
      await growToContent(tester);
      await shot('warning_10_hieu_luc');
    });

    golden('11 Bản tin đã thu hồi', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await openTab(tester, 'Tin');
      await tester.tap(find.widgetWithText(AppChip, 'Cảnh báo'));
      await tester.pumpAndSettle();
      await tapWarning(tester, 10);
      await growToContent(tester);
      await shot('warning_11_thu_hoi');
    });

    golden('12 Cẩm nang, hai bài đã lưu', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv();
      await saveArticle(env, 'dau-hieu-sat-lo-dat');
      await saveArticle(env, 'cham-soc-trau-bo-ngay-ret');
      await pumpApp(tester, env);
      await openTab(tester, 'Thêm');
      await tester.tap(find.text('Cẩm nang ứng phó'));
      await tester.pumpAndSettle();
      await growToContent(tester);
      await shot('guide_12_cam_nang');
    });

    golden('đang tải', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv()..api.hang = true;
      await pumpLoading(tester, env);
      await tester.tap(find.descendant(of: find.byType(AppTabBar), matching: find.text('Tin')));
      await tester.pump(const Duration(milliseconds: 300));
      await shot('news_dang_tai');
      env.api.release();
      await tester.tap(find.descendant(of: find.byType(AppTabBar), matching: find.text('Trang chủ')));
      await tester.pumpAndSettle();
    });

    golden('lỗi, chưa có dữ liệu', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv()..api.offline = true);
      await openTab(tester, 'Tin');
      await shot('news_loi');
    });

    golden('mất mạng, dữ liệu cũ', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv()..now = DateTime(2026, 12, 10, 13, 7);
      await pumpApp(tester, env);
      await openTab(tester, 'Tin'); // tải và lưu danh sách
      env
        ..api.offline = true
        ..now = testNow;
      await pumpApp(tester, env, key: UniqueKey());
      await openTab(tester, 'Tin');
      await shot('news_offline');
    });

    golden('cỡ chữ 200%: danh sách', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv());
      await openTab(tester, 'Tin');
      await shot('news_chu200');
    });

    golden('cỡ chữ 200%: chi tiết tin', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv());
      await openTab(tester, 'Tin');
      final title = find.text('Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi');
      await scrollTo(tester, title);
      await tester.tap(title);
      await tester.pumpAndSettle();
      await shot('article_chu200');
    });

    golden('cỡ chữ 200%: chi tiết bản tin', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv());
      await openTab(tester, 'Tin');
      await tapWarning(tester, 12);
      await shot('warning_chu200');
    });
  });

  group('Phản ánh', () {
    /// Đi thẳng tới một đường dẫn của app.
    Future<void> goTo(WidgetTester tester, String path, {bool settle = true}) async {
      GoRouter.of(tester.element(find.byType(Navigator).first)).go(path);
      if (settle) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    /// Hàng chờ và danh sách như ảnh 17: 1 chờ gửi, 1 bị từ chối, 4 đã gửi.
    TestEnv listEnv() {
      final env = TestEnv();
      env.api.postError = const ApiException(ApiErrorKind.offline); // phản ánh chờ gửi vẫn chờ
      env.user.values[UserKey.outbox] = [
        ReportForm(
          key: 'k-1',
          type: const CodeName('sat-lo', 'Sạt lở đất đá'),
          text: 'Đất đá sạt xuống lấp nửa mặt đường.',
          place: 'Gần cầu tràn',
          photos: ['k-1/anh0.jpg', 'k-1/anh1.jpg'],
          savedAt: DateTime(2026, 12, 8, 16, 52),
        ).toJson(),
        ReportForm(
          key: 'k-2',
          type: const CodeName('nha-hu-hai', 'Nhà cửa hư hại'),
          text: 'Mái nhà bị tốc một nửa.',
          place: 'Xóm Nà Mạ',
          photos: ['k-2/anh0.jpg', 'k-2/anh1.jpg'],
          savedAt: DateTime(2026, 12, 8, 10, 5),
          error: 'Máy chủ không nhận ảnh thứ 2.',
          fieldErrors: {'anh.1': 'Máy chủ không nhận ảnh thứ 2. Chọn ảnh khác rồi gửi lại.'},
        ).toJson(),
      ];
      env.photos.files.addAll(['k-1/anh0.jpg', 'k-1/anh1.jpg', 'k-2/anh0.jpg', 'k-2/anh1.jpg']);
      env.user.values[UserKey.myReports] = fixtureSentReports();
      return env;
    }

    golden('13 form trống', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/phan-anh');
      await growToContent(tester);
      await shot('report_13_form_trong');
    });

    golden('14 có 2 ảnh, lỗi loại sự việc và mô tả', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv();
      env.user.values[UserKey.draft] = ReportForm(
        key: 'k-14',
        hamletName: 'Bản Cằm',
        position: (lat: nearKv2.lat, lon: nearKv2.lon, accuracy: 12),
        locatedAt: DateTime(2026, 12, 10, 16, 48),
        text: 'Cây đổ',
        name: 'Nông Thị Hoa',
        phone: '0986214357',
        photos: ['k-14/anh0.jpg', 'k-14/anh1.jpg'],
      ).toJson();
      env.photos.files.addAll(['k-14/anh0.jpg', 'k-14/anh1.jpg']);
      await pumpApp(tester, env);
      await goTo(tester, '/them/phan-anh');
      final send = find.widgetWithText(AppButton, 'Gửi phản ánh');
      await scrollTo(tester, send);
      await tester.tap(send);
      await tester.pumpAndSettle();
      await growToContent(tester);
      await shot('report_14_loi_2_anh');
    });

    golden('15 gửi xong, mã phản ánh', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/phan-anh-xong?ma=R8MQ4TZH');
      await shot('report_15_da_gui');
    });

    golden('16 gửi lúc mất mạng, đã lưu', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/phan-anh-da-luu?luc=2026-12-08T16:52:00&anh=2');
      await shot('report_16_da_luu');
    });

    golden('15 gửi xong, cỡ chữ 200%, bản thử: hai nút ghim ở đáy', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv()..demo = true);
      await goTo(tester, '/them/phan-anh-xong?ma=R8MQ4TZH');
      await shot('report_15_da_gui_200_ban_thu');
    });

    golden('15 gửi xong, cỡ chữ 200%: mã một dòng, thu nhỏ cho vừa', (tester) async {
      phone(tester, dpr: 1, height: 1000, scale: 2);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/phan-anh-xong?ma=R8MQ4TZH');
      await shot('report_15_ma_200');
    });

    golden('16 đã lưu, cỡ chữ 200%, bản thử: hai nút ghim ở đáy', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv()..demo = true);
      await goTo(tester, '/them/phan-anh-da-luu?luc=2026-12-08T16:52:00&anh=2');
      await shot('report_16_da_luu_200_ban_thu');
    });

    golden('17 Phản ánh của tôi', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, listEnv());
      await goTo(tester, '/them/phan-anh-cua-toi');
      await growToContent(tester);
      await shot('report_17_danh_sach');
    });

    golden('18 chi tiết, đã xử lý, có ảnh', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv();
      env.user.values[UserKey.myReports] = [
        SentReport(
          code: 'K7P2QX9M',
          sentAt: DateTime(2026, 12, 5, 9, 12),
          type: const CodeName('cay-do-dien-dut', 'Cây đổ điện đứt'),
          text: 'Cây keo đổ chắn ngang đường liên xóm, kéo đứt dây điện hạ thế. Đã báo trưởng xóm.',
          place: 'Thôn Vũ Loan · đường liên xóm, gần cầu tràn',
          thumbs: ['k/anh0_t.jpg', 'k/anh1_t.jpg'],
        ).toJson(),
      ];
      await pumpApp(tester, env);
      await goTo(tester, '/them/phan-anh-cua-toi/K7P2QX9M');
      await growToContent(tester);
      await shot('report_18_chi_tiet');
    });

    golden('19 chưa gửi phản ánh nào', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/phan-anh-cua-toi');
      await shot('report_19_trong');
    });

    golden('danh sách đang tải trạng thái', (tester) async {
      phone(tester, dpr: 1);
      final env = listEnv();
      env.user.values.remove(UserKey.outbox);
      await pumpApp(tester, env);
      env.api.hang = true;
      await goTo(tester, '/them/phan-anh-cua-toi', settle: false);
      await shot('report_dang_tai');
      env.api.release();
    });

    golden('chi tiết lỗi, chưa có dữ liệu', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv();
      await pumpApp(tester, env);
      env.api.offline = true;
      await goTo(tester, '/them/phan-anh-cua-toi/K7P2QX9M');
      await shot('report_loi');
    });

    golden('danh sách mất mạng, trạng thái cũ', (tester) async {
      phone(tester, dpr: 1);
      final env = listEnv()..now = DateTime(2026, 12, 10, 13, 7);
      await pumpApp(tester, env);
      await goTo(tester, '/them/phan-anh-cua-toi');
      env
        ..api.offline = true
        ..now = testNow;
      await pumpApp(tester, env, key: UniqueKey());
      await goTo(tester, '/them/phan-anh-cua-toi');
      await shot('report_offline');
    });

    golden('cỡ chữ 200%: form', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/phan-anh');
      await scrollTo(tester, find.text('Ảnh hiện trường'));
      await shot('report_form_chu200');
    });

    golden('cỡ chữ 200%: danh sách', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, listEnv());
      await goTo(tester, '/them/phan-anh-cua-toi');
      await scrollTo(tester, find.text('Chưa gửi được (1)'));
      await shot('report_list_chu200');
    });

    golden('cỡ chữ 200%: chi tiết', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/phan-anh-cua-toi/K7P2QX9M');
      await shot('report_detail_chu200');
    });
  });

  group('Thêm, lần mở đầu, trợ lý, ảnh và video', () {
    Future<void> goTo(WidgetTester tester, String path, {bool settle = true}) async {
      GoRouter.of(tester.element(find.byType(Navigator).first)).go(path);
      if (settle) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    TestEnv withHamlet() => TestEnv()..user.values[UserKey.hamlet] = 'Bản Cằm';

    golden('20 Thêm', (tester) async {
      phone(tester, dpr: 1);
      final catalog = await RecordedApi().get('/api/danh-muc') as Map<String, Object?>;
      final env = TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/danh-muc': {
              ...catalog,
              'so_truc_ban': {'so': '02083123456', 'ten': 'Trực ban UBND xã'},
            },
          },
        ),
      );
      env.user.values[UserKey.hamlet] = 'Bản Cằm';
      env.api.postError = const ApiException(ApiErrorKind.offline); // phản ánh chờ gửi vẫn chờ
      env.user.values[UserKey.outbox] = [
        ReportForm(
          key: 'k-1',
          type: const CodeName('sat-lo', 'Sạt lở đất đá'),
          text: 'Đất đá sạt.',
          place: 'Cầu tràn',
        ).toJson(),
      ];
      await pumpApp(tester, env);
      await goTo(tester, '/them');
      await shot('more_20_them');
    });

    golden('21 lần mở đầu, chọn thôn', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv()..firstRun = true;
      await pumpApp(tester, env);
      await tester.tap(find.text('Bản Cằm'));
      await tester.pumpAndSettle();
      await shot('onboarding_21_chon_thon');
    });

    golden('22 lần mở đầu, ở ngoài xã', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv(location: FakeLocation(position: outsideCommune))..firstRun = true;
      await pumpApp(tester, env);
      await tester.tap(find.text('Dùng vị trí của tôi'));
      await tester.pumpAndSettle();
      await growToContent(tester);
      await shot('onboarding_22_ngoai_xa');
    });

    golden('24 lần mở đầu, bước vị trí', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv()..firstRun = true;
      await pumpApp(tester, env);
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      await shot('onboarding_24_vi_tri');
    });

    for (final blocked in [false, true]) {
      golden(blocked ? '26 xin quyền máy ảnh, đã từ chối hẳn' : '25 xin quyền máy ảnh', (tester) async {
        phone(tester, dpr: 1);
        await pumpApp(tester, TestEnv()..realPermissionPage = true);
        showPermissionPage(AppPermission.camera, blocked: blocked);
        await tester.pumpAndSettle();
        await shot(blocked ? 'permission_26_tu_choi' : 'permission_25_may_anh');
      });
    }

    golden('27 Cài đặt thông báo (đang ẩn)', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, withHamlet());
      await goTo(tester, '/them/cai-dat-thong-bao');
      await growToContent(tester);
      await shot('notif_27_cai_dat');
    });

    golden('29 trợ lý AI, chưa hỏi', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, withHamlet());
      await goTo(tester, '/them/tro-ly');
      await growToContent(tester);
      await shot('ai_29_chua_hoi');
    });

    golden('30 trợ lý AI, 2 lượt hỏi đáp', (tester) async {
      phone(tester, dpr: 1, height: 1290);
      final env = withHamlet()..now = DateTime(2026, 12, 8, 16, 52);
      env.api.serverNow = env.now;
      await pumpApp(tester, env);
      await goTo(tester, '/them/tro-ly');
      await tester.tap(find.text('Đêm nay ở Bản Cằm có rét hại không?'));
      await tester.pumpAndSettle();
      env
        ..now = DateTime(2026, 12, 8, 16, 54)
        ..api.serverNow = env.now;
      await tester.enterText(find.byType(TextField).hitTestable(), 'Có được đốt than sưởi trong phòng không?');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Gửi câu hỏi'));
      await tester.pumpAndSettle();
      await shot('ai_30_hai_luot');
    });

    golden('30 trợ lý AI, danh bạ kèm câu trả lời và câu trả lời dự phòng', (tester) async {
      phone(tester, dpr: 1, height: 1100);
      final env = withHamlet();
      await pumpApp(tester, env);
      await goTo(tester, '/them/tro-ly');
      for (final q in ['Thấy dấu hiệu sạt lở thì làm gì?', 'Hỏi gì đó']) {
        await tester.enterText(find.byType(TextField).hitTestable(), q);
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('Gửi câu hỏi'));
        await tester.pumpAndSettle();
      }
      await shot('ai_30_danh_ba_du_phong');
    });

    golden('31 Giới thiệu', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/gioi-thieu');
      await growToContent(tester);
      await shot('about_31_gioi_thieu');
    });

    golden('33 lưới album', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/anh-video');
      await growToContent(tester);
      await shot('media_33_album');
    });

    golden('34 trong album', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/anh-video/dien-tap-ung-pho-sat-lo-khu-vuc-4');
      await growToContent(tester);
      await shot('media_34_trong_album');
    });

    golden('35 danh sách video', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, TestEnv());
      await goTo(tester, '/them/anh-video?tab=video');
      await growToContent(tester);
      await shot('media_35_video');
    });

    golden('ảnh và video đang tải', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv();
      await pumpApp(tester, env);
      env.api.hang = true;
      await goTo(tester, '/them/anh-video', settle: false);
      await shot('media_dang_tai');
      env.api.release();
      await tester.pumpAndSettle();
    });

    golden('ảnh và video mất mạng, dữ liệu cũ', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv()..now = DateTime(2026, 12, 10, 13, 7);
      await pumpApp(tester, env);
      await goTo(tester, '/them/anh-video');
      env
        ..api.offline = true
        ..now = testNow.add(const Duration(days: 2)); // bản lưu đã hết hạn
      await tester.drag(find.byType(ListView).hitTestable(), const Offset(0, 300));
      await tester.pumpAndSettle();
      await shot('media_mat_mang');
    });

    golden('cỡ chữ 200%: Thêm', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, withHamlet());
      await goTo(tester, '/them');
      await shot('more_200');
    });

    golden('cỡ chữ 200%: lần mở đầu, chọn thôn', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv()..firstRun = true);
      await shot('onboarding_200');
    });

    golden('cỡ chữ 200%: trợ lý AI', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, withHamlet());
      await goTo(tester, '/them/tro-ly');
      await shot('ai_200');
    });

    golden('cỡ chữ 200%: bảng Gọi khẩn cấp', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, TestEnv());
      await tester.tap(find.bySemanticsLabel('Gọi khẩn cấp'));
      await tester.pumpAndSettle();
      await shot('home_05_khan_cap_200');
    });

    golden('cỡ chữ 200%: danh bạ dưới câu trả lời của trợ lý', (tester) async {
      phone(tester, dpr: 1, height: 1400, scale: 2);
      await pumpApp(tester, withHamlet());
      await goTo(tester, '/them/tro-ly');
      await tester.enterText(find.byType(TextField).hitTestable(), 'Thấy dấu hiệu sạt lở thì làm gì?');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Gửi câu hỏi'));
      await tester.pumpAndSettle();
      await shot('ai_30_danh_ba_200');
    });
  });

  // Google Maps không vẽ được trong test: phần nằm trên bản đồ (chip, nút, thanh thời gian, bảng trượt,
  // tìm kiếm) chụp trên nền vẽ tay từ lớp đã lưu (PaintedMapCanvas). Lưới dự báo trong test là lưới thô giả.
  group('Bản đồ', () {
    Finder chip(String label) => find.widgetWithText(AppChip, label).hitTestable();

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> openMap(WidgetTester tester, TestEnv env, {double scale = 1}) async {
      phone(tester, dpr: 1, scale: scale);
      await pumpApp(tester, env);
      await openTab(tester, 'Bản đồ');
    }

    /// Phóng tới điểm #[stt] rồi chạm vào nó.
    Future<void> openPoint(WidgetTester tester, int stt, {double zoom = 15}) async {
      final c = tester.state<PaintedMapCanvasState>(find.byType(PaintedMapCanvas));
      final p = tester
          .widget<PaintedMapCanvas>(find.byType(PaintedMapCanvas))
          .args
          .scene
          .points
          .firstWhere((p) => p.stt == stt && p.kind == PointKind.landslide);
      await c.moveTo(p.position, zoom);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(find.byType(PaintedMapCanvas)) + c.offsetOf(p.position));
      await tester.pumpAndSettle();
    }

    Future<void> search(WidgetTester tester, String text) async {
      await tap(tester, find.bySemanticsLabel('Tìm kiếm').hitTestable());
      await tester.enterText(find.byType(TextField).hitTestable(), text);
      await tester.pumpAndSettle();
    }

    golden('01 thanh thời gian thu gọn', (tester) async {
      await openMap(tester, TestEnv());
      await tap(tester, chip('Sạt lở'));
      await shot('ban_do_01_thu_gon');
    });

    golden('02 thanh thời gian mở rộng', (tester) async {
      await openMap(tester, TestEnv());
      await tap(tester, chip('Sạt lở'));
      await tap(tester, find.bySemanticsLabel('Mở rộng thanh thời gian'));
      await shot('ban_do_02_mo_rong');
    });

    golden('03 chi tiết điểm', (tester) async {
      await openMap(tester, TestEnv());
      await tap(tester, chip('Sạt lở'));
      await openPoint(tester, 122);
      await shot('ban_do_03_chi_tiet');
    });

    golden('04 chú giải', (tester) async {
      await openMap(tester, TestEnv());
      await tap(tester, chip('Sạt lở'));
      await tap(tester, find.bySemanticsLabel('Chú giải').hitTestable());
      await shot('ban_do_04_chu_giai');
      // Cuối bảng: dòng vòng nguy hiểm 300 m (giai đoạn 8).
      await tester.drag(find.text('Đường và vùng'), const Offset(0, -300));
      await tester.pumpAndSettle();
      await shot('ban_do_04_chu_giai_cuoi');
    });

    golden('05 tìm kiếm', (tester) async {
      await openMap(tester, TestEnv());
      await search(tester, 'taluy');
      await shot('ban_do_05_tim_kiem');
    });

    golden('06 bảng lớp thẻ Thiên tai', (tester) async {
      await openMap(tester, TestEnv());
      await tap(tester, chip('Sạt lở'));
      await tap(tester, find.bySemanticsLabel('Lớp bản đồ').hitTestable());
      await shot('ban_do_06_lop_thien_tai');
    });

    golden('07 bảng lớp thẻ Nền', (tester) async {
      await openMap(tester, TestEnv());
      await tap(tester, find.bySemanticsLabel('Lớp bản đồ').hitTestable());
      await tap(tester, find.text('Nền').hitTestable());
      await shot('ban_do_07_lop_nen');
      // Cuối thẻ: nhóm Điểm nguy cơ, Ứng phó theo danh sách lớp của máy chủ.
      await tester.drag(find.text('Hành chính'), const Offset(0, -400));
      await tester.pumpAndSettle();
      await shot('ban_do_07_lop_nen_cuoi');
    });

    golden('04 chú giải khi bật lớp Dân cư', (tester) async {
      final env = TestEnv();
      env.user.values[UserKey.settings] = {
        'ban_do': {
          'bat': ['dan-cu'],
        },
      };
      await openMap(tester, env);
      await tap(tester, find.bySemanticsLabel('Chú giải').hitTestable());
      await tester.drag(find.text('Đường và vùng'), const Offset(0, -400));
      await tester.pumpAndSettle();
      await shot('ban_do_04_chu_giai_dan_cu');
    });

    golden('08 chi tiết điểm toàn màn hình', (tester) async {
      await openMap(tester, TestEnv());
      await openPoint(tester, 122);
      await tester.drag(find.text('Điểm sạt lở #122'), const Offset(0, -500));
      await tester.pumpAndSettle();
      await shot('ban_do_08_chi_tiet_toan_man');
    });

    MapScene sceneOf(WidgetTester tester) => tester.widget<PaintedMapCanvas>(find.byType(PaintedMapCanvas)).args.scene;

    Future<void> tapAt(WidgetTester tester, LatLon p, {double zoom = 15}) async {
      final c = tester.state<PaintedMapCanvasState>(find.byType(PaintedMapCanvas));
      await c.moveTo(p, zoom);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(find.byType(PaintedMapCanvas)) + c.offsetOf(p));
      await tester.pumpAndSettle();
    }

    golden('12 giá trị ô lưới tại chỗ chạm', (tester) async {
      await openMap(tester, TestEnv());
      await tap(tester, chip('Sạt lở'));
      final s = sceneOf(tester);
      final g = s.grid!;
      // Ô có mức, cách mọi ghim hơn 300 m (nhìn ở mức phóng 15 không chạm nhầm ghim).
      LatLon center(int i) {
        final c = g.grid.corners, o = i * 8;
        return (
          lat: g.grid.south + (c[o + 1] + c[o + 3] + c[o + 5] + c[o + 7]) / 4,
          lon: g.grid.west + (c[o] + c[o + 2] + c[o + 4] + c[o + 6]) / 4,
        );
      }

      final i = [
        for (var i = 0; i < g.grid.length; i += 37)
          if ((g.layer.levelOf(cellValue(g.values, i, g.layer))?.label ?? '') == 'Trung bình' &&
              s.points.every((q) => distanceMeters(center(i).lat, center(i).lon, q.lat, q.lon) > 300))
            i,
      ].first;
      await tapAt(tester, center(i));
      await shot('ban_do_12_gia_tri_o');
    });

    golden('13 lớp Thời tiết hiện tại', (tester) async {
      await openMap(tester, TestEnv());
      final c = tester.state<PaintedMapCanvasState>(find.byType(PaintedMapCanvas));
      await c.moveTo((lat: 22.29, lon: 106.18), 13);
      await tester.pumpAndSettle();
      await shot('ban_do_13_thoi_tiet_hien_tai');
    });

    golden('14 tìm tên thôn', (tester) async {
      await openMap(tester, TestEnv());
      await search(tester, 'ban cam');
      await shot('ban_do_14_tim_thon');
      await tap(tester, find.text('Thôn Bản Cằm'));
      await shot('ban_do_14_tim_thon_vua_khung');
    });

    golden('15 chi tiết điểm: sao chép toạ độ', (tester) async {
      await openMap(tester, TestEnv());
      await openPoint(tester, 16);
      await shot('ban_do_15_chi_tiet_16');
      await tester.drag(find.text('Điểm sạt lở #16'), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Sao chép toạ độ'),
        200,
        scrollable: find.descendant(of: find.byType(PointDetail), matching: find.byType(Scrollable)).first,
      );
      await tester.pumpAndSettle();
      await shot('ban_do_15_sao_chep_toa_do');
    });

    golden('09 chưa bật lớp lưới', (tester) async {
      await openMap(tester, TestEnv());
      await shot('ban_do_09_chua_bat_luoi');
    });

    golden('10 tìm kiếm không có kết quả', (tester) async {
      await openMap(tester, TestEnv());
      await search(tester, 'cầu treo');
      await shot('ban_do_10_khong_ket_qua');
    });

    golden('11 mất mạng, lớp đã lưu', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv()..now = DateTime(2026, 12, 10, 13, 7);
      await pumpApp(tester, env);
      await openTab(tester, 'Bản đồ');
      await tap(tester, chip('Sạt lở'));
      env
        ..api.offline = true
        ..now = testNow.add(const Duration(minutes: 30));
      await pumpApp(tester, env, key: UniqueKey());
      await openTab(tester, 'Bản đồ');
      await shot('ban_do_11_mat_mang');
    });

    golden('cỡ chữ 200%: thanh thời gian mở rộng', (tester) async {
      await openMap(tester, TestEnv(), scale: 2);
      await tap(tester, chip('Sạt lở'));
      await tap(tester, find.bySemanticsLabel('Mở rộng thanh thời gian'));
      await shot('ban_do_200_mo_rong');
    });

    golden('cỡ chữ 200%: chi tiết điểm', (tester) async {
      await openMap(tester, TestEnv(), scale: 2);
      await openPoint(tester, 122);
      await shot('ban_do_200_chi_tiet');
    });
  });

  // Giai đoạn 8: cảnh báo vùng nguy hiểm khi app đang mở (mục 19). Máy đứng cách điểm sạt lở #121 (Cao) 150 m.
  group('Vùng nguy hiểm', () {
    Future<void> zoomToMe(WidgetTester tester) async {
      await tester.state<PaintedMapCanvasState>(find.byType(PaintedMapCanvas)).moveTo(me, 15);
      await tester.pumpAndSettle();
    }

    golden('01 Trang chủ: dải nhắc', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, dangerEnv());
      await shot('vung_01_trang_chu');
    });

    golden('02 Bản đồ: vòng 300 m, dải cảnh báo, chấm vị trí có vòng màu cấp', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, dangerEnv());
      await openTab(tester, 'Bản đồ');
      await zoomToMe(tester);
      await shot('vung_02_ban_do');
    });

    golden('06 Bản đồ: bản tin ngập cấp 3, vòng 200 m quanh điểm ngập', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, floodEnv());
      await tester.tap(find.text('Tôi đã an toàn'));
      await tester.pumpAndSettle();
      await openTab(tester, 'Bản đồ');
      await tester.state<PaintedMapCanvasState>(find.byType(PaintedMapCanvas)).moveTo(p152, 15);
      await tester.pumpAndSettle();
      await shot('vung_06_ban_do_ngap_cap_3');
    });

    golden('03 báo bản tin cấp 2', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, dangerEnv(overrides: level2()));
      await shot('vung_03_bao_cap_2');
    });

    golden('04 màn khẩn', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, dangerEnv(overrides: level3()));
      await shot('vung_04_man_khan');
      await tester.tap(find.text('Tôi đã an toàn')); // tắt hẹn giờ 60 giây
      await tester.pumpAndSettle();
    });

    // Máy ở Bản Cằm, cách điểm ngập #140 của Văn Học 150 m; bản tin chỉ cho Văn Học.
    TestEnv nearbyEnv(int cap) => dangerEnv(
      at: (lat: 22.29348, lon: 106.144179),
      overrides: {
        '/api/canh-bao': {
          'items': [
            warningJson(id: 62, cap: cap, kind: 'ngap', areas: const ['Thôn Văn Học']),
          ],
        },
      },
    );

    golden('07 báo cấp 2 khi chỉ ở gần vùng cảnh báo', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, nearbyEnv(2));
      await shot('vung_07_bao_cap_2_gan');
    });

    for (final (scale, name) in [(1.0, 'vung_08_man_khan_gan'), (2.0, 'vung_200_man_khan_gan')]) {
      golden('08 màn khẩn khi chỉ ở gần vùng cảnh báo, cỡ chữ $scale', (tester) async {
        phone(tester, dpr: 1, scale: scale);
        await pumpApp(tester, nearbyEnv(3));
        await shot(name);
        await tester.tap(find.text('Tôi đã an toàn'));
        await tester.pumpAndSettle();
      });
    }

    golden('05 màn khẩn đã tắt âm báo', (tester) async {
      phone(tester, dpr: 1);
      await pumpApp(tester, dangerEnv(overrides: level3()));
      await tester.tap(find.text('Tắt âm báo'));
      await tester.pumpAndSettle();
      await shot('vung_05_man_khan_tat_am');
    });

    golden('cỡ chữ 200%: màn khẩn', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, dangerEnv(overrides: level3()));
      await shot('vung_200_man_khan');
      // Kéo phần chữ lên: nút vẫn ghim ở đáy.
      await tester.drag(find.text('Nguy cơ sạt lở đất'), const Offset(0, -600));
      await tester.pumpAndSettle();
      await shot('vung_200_man_khan_cuoi');
      await tester.tap(find.text('Tôi đã an toàn'));
      await tester.pumpAndSettle();
    });

    golden('cỡ chữ 200%: dải cảnh báo trên Bản đồ', (tester) async {
      phone(tester, dpr: 1, scale: 2);
      await pumpApp(tester, dangerEnv());
      await openTab(tester, 'Bản đồ');
      await zoomToMe(tester);
      await shot('vung_200_ban_do');
    });
  });
}
