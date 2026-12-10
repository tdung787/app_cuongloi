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
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/features/warnings/presentation/warning_card.dart';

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
              '/api/tin-tuc': {'data': <Object>[], 'trang': 1, 'so_trang': 1, 'tong': 0},
            },
          ),
        ),
      );
      await openTab(tester, 'Tin');
      await tester.tap(find.widgetWithText(AppChip, 'Chỉ đạo'));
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

    golden('10 Bản tin đang hiệu lực, thôn của bạn', (tester) async {
      phone(tester, dpr: 1);
      final env = TestEnv();
      await env.user.write(UserKey.hamlet, 2);
      await pumpApp(tester, env);
      await openTab(tester, 'Tin');
      await tapWarning(tester, 12);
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
}
