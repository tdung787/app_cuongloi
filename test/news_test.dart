import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/utils/format.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_header.dart';
import 'package:pcttcuongloi/features/news/presentation/article_html.dart';
import 'package:pcttcuongloi/features/news/presentation/news_card.dart';
import 'package:pcttcuongloi/features/warnings/presentation/warning_card.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

const emptyNews = {'data': <Object>[], 'trang': 1, 'so_trang': 1, 'tong': 0};

Future<void> openArticle(WidgetTester tester, String title) async {
  await scrollTo(tester, find.text(title).first);
  await tester.tap(find.text(title).first);
  await tester.pumpAndSettle();
}

/// Về đầu danh sách (liên kết quay lại nằm trên cùng).
Future<void> toTop(WidgetTester tester) async {
  await tester.fling(mainList(), const Offset(0, 5000), 5000);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  group('Định dạng và nội dung bài', () {
    test('số đếm, dung lượng, ngày', () {
      expect([fmtCount(156), fmtCount(1204), fmtCount(1234567)], ['156', '1.204', '1.234.567']);
      expect([fmtBytes(250880), fmtBytes(1258291)], ['245 KB', '1,2 MB']);
      expect(ddmmyyyy(DateTime(2026, 12, 8)), '08/12/2026');
    });

    test('văn bản để nghe: mỗi khối một đoạn, bỏ thẻ', () {
      expect(htmlParagraphs('<p>Một <b>hai</b></p>\n<ul><li>Ba</li><li>Bốn</li></ul><h3>Năm</h3>'), [
        'Một hai',
        'Ba',
        'Bốn',
        'Năm',
      ]);
    });

    testWidgets('HTML: đoạn, danh sách có số, liên kết bấm được', (tester) async {
      Uri? opened;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ArticleHtml(
              html: '<p>Đầu <a href="https://vrain.vn">VRAIN</a></p><ol><li>Một</li><li>Hai</li></ol>',
              style: const TextStyle(fontSize: 16),
              onLink: (u) => opened = u,
            ),
          ),
        ),
      );
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('Hai'), findsOneWidget);
      await tester.tapOnText(find.textRange.ofSubstring('VRAIN'));
      expect(opened, Uri.parse('https://vrain.vn'));
    });
  });

  testWidgets('Tin, Tất cả: bản tin đang hiệu lực đứng đầu (cấp cao trước), rồi thẻ tin', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv());
    await openTab(tester, 'Tin');
    final cards = tester.widgetList<WarningCard>(find.byType(WarningCard)).map((c) => c.warning.id);
    expect(cards, [12, 11]); // bản đã thu hồi không có ở Tất cả
    expect(find.text('Toàn xã · Hiệu lực đến 18:00 18/12'), findsOneWidget);
    expect(find.byType(NewsCard), findsWidgets);
  });

  testWidgets('Cuộn xuống thì tải thêm trang 2 (mỗi trang 12 tin)', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await openTab(tester, 'Tin');
    await scrollTo(tester, find.text('Kiểm tra khu sơ tán tập trung trước mùa mưa'));
    expect(env.api.calls.where((c) => c.contains('trang=2')), isNotEmpty);
    await scrollThrough(tester, times: 3);
    expect(find.byType(NewsCardSkeleton), findsNothing); // hết trang thì bỏ khung xương cuối
  });

  testWidgets('Chip Cảnh báo: mọi bản tin, cả bản đã thu hồi; chuyên mục trống thì có câu riêng', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv(api: RecordedApi(overrides: {'/api/tin-tuc': emptyNews})));
    await openTab(tester, 'Tin');
    await tester.tap(find.widgetWithText(AppChip, 'Cảnh báo'));
    await tester.pumpAndSettle();
    expect(tester.widgetList<WarningCard>(find.byType(WarningCard)).map((c) => c.warning.id), contains(10));
    await tester.tap(find.widgetWithText(AppChip, 'Chỉ đạo'));
    await tester.pumpAndSettle();
    expect(find.text('Văn bản chỉ đạo sẽ được đăng tại đây.'), findsOneWidget);
  });

  testWidgets('Tìm tin: lọc theo chữ, không dấu cũng tìm được; không có kết quả thì nói rõ', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await openTab(tester, 'Tin');
    await tester.enterText(find.byType(TextField), 'sat lo');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(env.api.calls.last, contains('q=sat lo'));
    expect(find.textContaining('sạt lở'), findsWidgets);
    expect(find.textContaining('rét hại', findRichText: true), findsNothing);
    await tester.enterText(find.byType(TextField), 'xyzxyz');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Không tìm thấy tin nào khớp “xyzxyz”.'), findsOneWidget);
  });

  testWidgets('Chi tiết tin: ngày đăng, tệp PDF, chia sẻ, cỡ chữ lưu trên máy, nghe bài', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await openTab(tester, 'Tin');
    await openArticle(tester, 'Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi');
    expect(find.text('Đăng 14:30, 08/12/2026 · 156 lượt xem'), findsOneWidget);
    await scrollTo(tester, find.text('PDF · 245 KB · mở bằng trình xem của máy'));

    await tester.tap(find.text('Chia sẻ'));
    expect(env.shared.single, contains('https://pcttcuongloi.girc.edu.vn/tin-tuc/ban-tin-du-bao-thoi-tiet-3-ngay-toi'));

    await tester.tap(find.text('Cỡ chữ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lớn'));
    await tester.pumpAndSettle();
    expect((env.user.values[UserKey.settings]! as Map)['co_chu_bai'], 1.15);

    await tester.tap(find.text('Nghe bài'));
    await tester.pumpAndSettle();
    expect(env.speaker.spoken.single.first, 'Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi');

    env.speaker.available = false;
    await tester.tap(find.text('Nghe bài'));
    await tester.pumpAndSettle();
    expect(find.textContaining('chưa có giọng đọc tiếng Việt'), findsOneWidget);

    await toTop(tester);
    await tester.tap(find.text('Tin và cảnh báo').first); // quay lại
    await tester.pumpAndSettle();
    expect(find.byType(WarningCard), findsWidgets);
  });

  testWidgets('Chi tiết bản tin cảnh báo: cấp, hiệu lực, thôn của bạn đứng đầu, khuyến cáo đánh số', (tester) async {
    phone(tester);
    final env = TestEnv();
    await env.user.write(UserKey.hamlet, 3);
    await pumpApp(tester, env);
    await openTab(tester, 'Tin');
    await tester.tap(find.text('Cảnh báo rét hại trên địa bàn xã Cường Lợi'));
    await tester.pumpAndSettle();
    expect(find.text('Cấp 2 - Nguy cơ cao'), findsOneWidget);
    expect(find.text('Đang hiệu lực'), findsOneWidget);
    expect(find.text('Từ 18:00 08/12 đến 18:00 18/12'), findsOneWidget);
    expect(find.text('Phát lúc 11:30, 08/12 · UBND xã Cường Lợi'), findsOneWidget);
    final mine = tester.getTopLeft(find.text('Khu vực 3 - thôn của bạn'));
    final first = tester.getTopLeft(find.text('Khu vực 1'));
    expect(mine.dy < first.dy || (mine.dy == first.dy && mine.dx < first.dx), isTrue);
    await scrollTo(tester, find.text('4'));
    expect(find.text('Theo dõi bản tin trên app và loa truyền thanh của xã.'), findsOneWidget);

    await tester.tap(find.text('Chia sẻ'));
    expect(env.shared.single, contains('- Không đốt than, củi để sưởi trong phòng kín.'));

    await tester.tap(find.text('Xem trên bản đồ'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AppHeader)).height, 48 + 24); // đã sang tab Bản đồ
  });

  testWidgets('Bản tin đã thu hồi: ghi giờ thu hồi, nội dung vẫn đọc được', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv());
    await openTab(tester, 'Tin');
    await tester.tap(find.widgetWithText(AppChip, 'Cảnh báo'));
    await tester.pumpAndSettle();
    // Có cả tin thường cùng tiêu đề: chạm đúng thẻ bản tin.
    final revoked = find.byWidgetPredicate((w) => w is WarningCard && w.warning.id == 10);
    await scrollTo(tester, revoked);
    await tester.tap(revoked);
    await tester.pumpAndSettle();
    expect(find.text('Đã thu hồi'), findsOneWidget);
    expect(find.text('Đã thu hồi lúc 16:30, 08/12'), findsOneWidget);
    await scrollTo(tester, find.text('Nội dung bản tin'));
  });

  testWidgets('Trang chủ: "Xem" mở bản tin cấp cao nhất, thẻ tin mở chi tiết tin', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv());
    await tester.tap(find.text('Xem'));
    await tester.pumpAndSettle();
    expect(find.text('Cảnh báo rét hại trên địa bàn xã Cường Lợi'), findsOneWidget);
    await openTab(tester, 'Trang chủ');
    await openArticle(tester, 'UBND xã chỉ đạo phòng, chống rét cho người và gia súc');
    expect(find.textContaining('lượt xem'), findsOneWidget);
  });

  testWidgets('Cẩm nang: bài đã mở được lưu, gom vào "Đọc được khi mất mạng", mở được khi mất mạng', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await openTab(tester, 'Thêm');
    await tester.tap(find.text('Cẩm nang ứng phó'));
    await tester.pumpAndSettle();
    expect(find.text('Đọc được khi mất mạng'), findsNothing);
    await openArticle(tester, 'Cách chăm sóc trâu bò trong những ngày rét đậm, rét hại');
    await toTop(tester);
    await tester.tap(find.text('Cẩm nang ứng phó').first);
    await tester.pumpAndSettle();
    expect(find.text('Đọc được khi mất mạng'), findsOneWidget);
    expect(find.text('Đã lưu'), findsNWidgets(2)); // ở nhóm đã lưu và trong Tất cả bài

    env.api.offline = true;
    await openArticle(tester, 'Cách chăm sóc trâu bò trong những ngày rét đậm, rét hại');
    expect(find.textContaining('lượt xem'), findsOneWidget);
  });

  for (final (name, open) in <(String, Future<void> Function(WidgetTester))>[
    ('danh sách Tin', (t) => openTab(t, 'Tin')),
    (
      'chi tiết tin',
      (t) async {
        await openTab(t, 'Tin');
        await openArticle(t, 'Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi');
      },
    ),
    (
      'chi tiết bản tin cảnh báo',
      (t) async {
        await openTab(t, 'Tin');
        await openArticle(t, 'Cảnh báo rét hại trên địa bàn xã Cường Lợi');
      },
    ),
  ]) {
    testWidgets('Cỡ chữ 200%: $name không vỡ bố cục', (tester) async {
      phone(tester, scale: 2);
      await pumpApp(tester, TestEnv());
      await open(tester);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester, times: 10);
    });
  }
}
