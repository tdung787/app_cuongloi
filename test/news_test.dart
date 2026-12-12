import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/utils/format.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/features/news/domain/news.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_header.dart';
import 'package:pcttcuongloi/features/news/presentation/news_card.dart';
import 'package:pcttcuongloi/features/news/presentation/news_list_page.dart' show emptyNewsText;
import 'package:pcttcuongloi/features/warnings/presentation/warning_card.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

const emptyNews = {'items': <Object>[], 'trang': 1, 'so_trang': 1, 'tong': 0};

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

    test('kiểu MIME của tệp đính kèm ra nhãn ngắn; kiểu lạ lấy đuôi tệp', () {
      expect(fileTypeLabel('application/pdf', 'https://x/a.pdf'), 'PDF');
      expect(
        fileTypeLabel('application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'https://x/a'),
        'DOCX',
      );
      expect(fileTypeLabel('application/x-la', 'https://x/b.odt?tai=1'), 'ODT');
      expect(fileTypeLabel(null, 'https://x/khong-duoi'), 'Tệp');
    });

    test('nhãn "Mới": đăng trong 48 giờ so với giờ máy chủ (header Date), không theo đồng hồ máy', () {
      final server = DateTime.utc(2026, 12, 10, 7, 16); // 14:16 giờ Việt Nam
      expect(isNewAt(DateTime.utc(2026, 12, 8, 7, 30), server), isTrue); // 47 giờ 46 phút
      expect(isNewAt(DateTime.utc(2026, 12, 8, 7, 0), server), isFalse); // 48 giờ 16 phút
      expect(isNewAt(DateTime.utc(2026, 12, 11), server), isFalse); // giờ đăng sau giờ máy chủ
      final page = NewsPage.fromJson({
        'items': [
          {
            'slug': 'a',
            'tieu_de': 'A',
            'chuyen_muc': 'du-bao',
            'chuyen_muc_nhan': 'Dự báo',
            'xuat_ban_luc': '2026-12-09T08:00:00+07:00',
            'anh': 'https://x/a.jpg',
            'anh_nho': null,
          },
        ],
        'trang': 1,
        'so_trang': 1,
        'tong': 1,
        serverDateKey: server.toIso8601String(),
      });
      expect(page.items.single.isNew, isTrue);
      expect(page.items.single.thumb, 'https://x/a.jpg'); // không có ảnh nhỏ thì dùng ảnh lớn
      // Không biết giờ máy chủ (không có header Date) thì không gắn nhãn.
      final item = {
        'slug': 'a',
        'tieu_de': 'A',
        'chuyen_muc': 'du-bao',
        'xuat_ban_luc': '2026-12-09T08:00:00+07:00',
        'anh': 'https://x/a.jpg',
      };
      expect(NewsItem.fromJson(item).isNew, isFalse);
    });
  });

  testWidgets('Tin, Tất cả: bản tin đang hiệu lực đứng đầu (thứ tự máy chủ), rồi thẻ tin', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv());
    await openTab(tester, 'Tin');
    final cards = tester.widgetList<WarningCard>(find.byType(WarningCard)).map((c) => c.warning.id);
    expect(cards, [12, 11]); // bản đã thu hồi, bản chưa hiệu lực không có ở Tất cả
    expect(find.text('Toàn xã · Hiệu lực đến 18:00 15/12'), findsOneWidget);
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

  testWidgets('Chip Cảnh báo do app tạo, ngay sau Tất cả, lấy từ /api/canh-bao: mọi bản tin, cả bản đã thu hồi', (
    tester,
  ) async {
    phone(tester);
    final env = TestEnv(api: RecordedApi(overrides: {'/api/tin-tuc': emptyNews}));
    await pumpApp(tester, env);
    await openTab(tester, 'Tin');
    // Danh mục của máy chủ không có chuyên mục canh-bao.
    final chips = tester.widgetList<AppChip>(find.byType(AppChip)).map((c) => c.label).toList();
    expect(chips.take(3), ['Tất cả', 'Cảnh báo', 'Tin thời tiết']);
    expect(chips.where((l) => l == 'Cảnh báo'), hasLength(1));

    env.api.calls.clear();
    await tester.tap(find.widgetWithText(AppChip, 'Cảnh báo'));
    await tester.pumpAndSettle();
    expect(env.api.calls.where((c) => c.startsWith('/api/tin-tuc')), isEmpty, reason: 'không hỏi tin theo chuyên mục');
    // Mọi bản tin theo thứ tự máy chủ, cả bản chưa tới giờ hiệu lực (nhãn trung tính "Hiệu lực từ").
    expect(tester.widgetList<WarningCard>(find.byType(WarningCard)).map((c) => c.warning.id), [12, 11, 13, 10, 9]);
    expect(find.text('Khu vực 5, Khu vực 6 · Hiệu lực từ 18:00 11/12'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(AppChip, 'Chỉ đạo, điều hành'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppChip, 'Chỉ đạo, điều hành'));
    await tester.pumpAndSettle();
    expect(find.text('Văn bản chỉ đạo, điều hành sẽ được đăng tại đây.'), findsOneWidget);
  });

  testWidgets('Chip Cảnh báo, chưa có bản tin nào: câu trống riêng', (tester) async {
    phone(tester);
    await pumpApp(
      tester,
      TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/canh-bao': {'items': <Object>[]},
          },
        ),
      ),
    );
    await openTab(tester, 'Tin');
    await tester.tap(find.widgetWithText(AppChip, 'Cảnh báo'));
    await tester.pumpAndSettle();
    expect(find.text('Bản tin cảnh báo sẽ được đăng tại đây.'), findsOneWidget);
  });

  test('câu trống theo khoá chuyên mục thật của máy chủ', () {
    for (final k in ['thoi-tiet', 'thien-tai', 'chi-dao', 'bao-cao', 'huong-dan', 'hoat-dong']) {
      expect(emptyNewsText(k), isNot(emptyNewsText(null)), reason: k);
    }
  });

  testWidgets('Tìm tin: lọc theo chữ (máy chủ tìm phân biệt dấu); không có kết quả thì nói rõ', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await openTab(tester, 'Tin');
    await tester.enterText(find.byType(TextField), 'sạt lở');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(env.api.calls.last, contains('q=sạt lở'));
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
    expect(find.text('Đăng 14:30, 08/12/2026'), findsOneWidget); // máy chủ không có lượt xem
    expect(find.textContaining('Ngày 09/12: nhiều mây'), findsOneWidget); // đoạn văn thuần (doan_van)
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

  testWidgets('Chi tiết bản tin cảnh báo: cấp, hiệu lực, toàn xã, khuyến cáo đánh số', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await openTab(tester, 'Tin');
    await tester.tap(find.text('Cảnh báo rét hại trên địa bàn xã Cường Lợi').first);
    await tester.pumpAndSettle();
    expect(find.text('Cấp 2 - Nguy cơ cao'), findsOneWidget);
    expect(find.text('Đang hiệu lực'), findsOneWidget);
    expect(find.text('Từ 18:00 09/12 đến 18:00 15/12'), findsOneWidget);
    expect(find.text('Phát lúc 11:30, 08/12 · UBND xã Cường Lợi'), findsOneWidget);
    expect(find.text('Toàn xã'), findsOneWidget); // khu_vuc rỗng
    await scrollTo(tester, find.text('4'));
    expect(find.text('Theo dõi bản tin trên app và loa truyền thanh của xã.'), findsOneWidget);

    await tester.tap(find.text('Chia sẻ'));
    expect(env.shared.single, contains('- Không đốt than, củi để sưởi trong phòng kín.'));

    await tester.tap(find.text('Xem trên bản đồ'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AppHeader)).height, 48 + 24); // đã sang tab Bản đồ
  });

  testWidgets('Chi tiết bản tin: khu vực (tên điểm đo) của thôn người dùng đứng đầu', (tester) async {
    phone(tester);
    final env = TestEnv();
    // Khuổi Củng: điểm đo gần tâm xóm nhất là Khu vực 5 (chưa có khu_vuc_cua_thon).
    await env.user.write(UserKey.hamlet, '[MẪU] Xóm Mẫu Khuổi Củng');
    await pumpApp(tester, env);
    await openTab(tester, 'Tin');
    await tester.tap(find.text('Cảnh báo mưa lớn cục bộ ở Khu vực 4, 5, 6').first);
    await tester.pumpAndSettle();
    final mine = tester.getTopLeft(find.text('Khu vực 5 - khu vực của bạn'));
    final first = tester.getTopLeft(find.text('Khu vực 4'));
    expect(mine.dy < first.dy || (mine.dy == first.dy && mine.dx < first.dx), isTrue);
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
    expect(find.text('Phát lúc 11:30, 08/12 · UBND xã Cường Lợi'), findsOneWidget); // chi tiết bản tin rét hại
    await openTab(tester, 'Trang chủ');
    await openArticle(tester, 'UBND xã chỉ đạo phòng, chống rét cho người và gia súc');
    expect(find.textContaining('Đăng 11:20'), findsOneWidget);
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
    expect(find.textContaining('Đăng '), findsOneWidget);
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
