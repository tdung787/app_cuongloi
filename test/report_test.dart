import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/network/json_api.dart';
import 'package:pcttcuongloi/core/theme/tokens.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/core/widgets/app_button.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/core/widgets/app_text_field.dart';
import 'package:pcttcuongloi/features/reports/domain/report.dart';
import 'package:pcttcuongloi/features/reports/presentation/report_widgets.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

/// Đi thẳng tới một đường dẫn của app.
Future<void> goTo(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Navigator).first)).go(path);
  await tester.pumpAndSettle();
}

Finder field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppTextField && w.label == label),
  matching: find.byType(TextField),
);

Future<void> tapText(WidgetTester tester, String text) async {
  await hideKeyboard(tester);
  await scrollTo(tester, find.text(text).first);
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

/// Điền đủ form: loại, mô tả, địa điểm, 2 ảnh từ thư viện.
Future<void> fillForm(WidgetTester tester, TestEnv env) async {
  await goTo(tester, '/them/phan-anh');
  await scrollTo(tester, field('Mô tả địa điểm'));
  await tester.enterText(field('Mô tả địa điểm'), 'Gần cầu tràn Khu vực 2');
  await scrollTo(tester, find.widgetWithText(AppChip, 'Sạt lở đất đá'));
  await tester.tap(find.widgetWithText(AppChip, 'Sạt lở đất đá'));
  await tester.enterText(field('Mô tả sự việc'), 'Đất đá sạt xuống lấp nửa mặt đường liên xóm.');
  env.photos.nextPick = ['goc-1.jpg', 'goc-2.jpg'];
  await tapText(tester, 'Thư viện');
}

/// Đóng bàn phím: ô đang gõ tự cuộn về chỗ con trỏ, làm lệch chỗ bấm.
Future<void> hideKeyboard(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

Future<void> submit(WidgetTester tester) async {
  await hideKeyboard(tester);
  await scrollTo(tester, find.widgetWithText(AppButton, 'Gửi phản ánh'));
  await tester.tap(find.widgetWithText(AppButton, 'Gửi phản ánh'));
  await tester.pumpAndSettle();
}

Json? draftOf(TestEnv env) => env.user.values[UserKey.draft] as Json?;
List<Object?> outboxOf(TestEnv env) => (env.user.values[UserKey.outbox] as List?) ?? const [];
List<Object?> sentOf(TestEnv env) => (env.user.values[UserKey.myReports] as List?) ?? const [];

/// Phản ánh đang nằm trong hàng chờ (như đã bấm Gửi lúc mất mạng).
Json queued(String key, {String type = 'sat-lo', String? error, Map<String, String>? fieldErrors}) => ReportForm(
  key: key,
  type: CodeName(type, type == 'sat-lo' ? 'Sạt lở đất đá' : 'Nhà cửa hư hại'),
  text: 'Đất đá sạt xuống lấp nửa mặt đường.',
  place: 'Gần cầu tràn',
  photos: ['$key/anh0.jpg', '$key/anh1.jpg'],
  savedAt: DateTime(2026, 12, 8, 16, 52),
  error: error,
  fieldErrors: fieldErrors,
).toJson();

void main() {
  setUpAll(loadFonts);

  group('kiểm tra form', () {
    ReportForm form() => ReportForm(key: 'k');

    test('form trống: báo lỗi vị trí, loại, mô tả theo thứ tự trên form', () {
      expect(validateReport(form()), {
        'vi_tri': 'Bật vị trí hoặc ghi địa điểm cụ thể.',
        'loai': 'Chọn loại sự việc.',
        'mo_ta': 'Mô tả thêm một chút, ít nhất 10 ký tự.',
      });
    });

    test('có toạ độ thì không cần mô tả địa điểm; mô tả đếm theo chữ, bỏ khoảng trắng hai đầu', () {
      final f = form()
        ..position = (lat: 22.3, lon: 106.1, accuracy: 12)
        ..type = const CodeName('khac', 'Khác')
        ..text = '  Cây đổ   ';
      expect(validateReport(f), {'mo_ta': 'Mô tả thêm một chút, ít nhất 10 ký tự.'});
      f.text = 'Cây đổ chắn';
      expect(validateReport(f), isEmpty);
    });

    test('số điện thoại', () {
      for (final ok in ['0912345678', '0912 345 678', '0912.345.678', '+84912345678', '02083123456']) {
        expect(validPhone(ok), isTrue, reason: ok);
      }
      for (final bad in ['912345678', '091234567', '09123456789012', 'abc', '0912-34567x']) {
        expect(validPhone(bad), isFalse, reason: bad);
      }
      final f = form()..phone = '0912 34';
      expect(validateReport(f)['so_dien_thoai'], 'Số điện thoại chưa đúng, ví dụ 0912345678.');
    });

    test('mã phản ánh: 8 chữ và số, đổi chữ hoa, bỏ khoảng trắng', () {
      expect(normalizeReportCode(' k7p2 qx9m '), 'K7P2QX9M');
      expect(normalizeReportCode('K7P2QX9'), isNull);
      expect(normalizeReportCode('K7P2QX9M!'), isNull);
    });

    test('lưu và đọc lại bản nháp giữ nguyên khoá, toạ độ, ảnh; trường gửi đi đúng hợp đồng', () {
      final f = ReportForm(
        key: 'abc',
        type: const CodeName('ngap-ung', 'Ngập úng'),
        text: ' Nước ngập qua đường ',
        hamletName: 'Bản Cằm',
        position: (lat: 22.33, lon: 106.14, accuracy: 9.5),
        place: 'Gần cầu',
        phone: '0912 345 678',
        photos: ['abc/1.jpg'],
      );
      final back = ReportForm.fromJson(f.toJson());
      expect(back.key, 'abc');
      expect(back.position, (lat: 22.33, lon: 106.14, accuracy: 9.5));
      expect(back.photos, ['abc/1.jpg']);
      expect(back.placeText, 'Bản Cằm · Gần cầu');
      // Trường gửi đi theo máy chủ: `noi_dung`, `thon` (tên xóm); không bao giờ có `website` (ô bẫy chặn bot).
      expect(back.fields(), {
        'loai': 'ngap-ung',
        'noi_dung': 'Nước ngập qua đường',
        'thon': 'Bản Cằm',
        'lat': '22.33',
        'lon': '106.14',
        'vi_tri_mo_ta': 'Gần cầu',
        'so_dien_thoai': '0912345678',
      });
    });

    test('lỗi 422 của máy chủ về đúng ô trên form', () {
      expect(formFieldOf('anh.1'), 'anh');
      expect(formFieldOf('lat'), 'vi_tri');
      expect(formFieldOf('thon'), 'vi_tri');
      expect(formFieldOf('noi_dung'), 'mo_ta');
      expect(formFieldOf('thiet_bi'), '');
    });
  });

  testWidgets('mở form tạo Idempotency-Key và lưu ngay vào bản nháp; mở lại vẫn dùng khoá đó', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await openTab(tester, 'Thêm');
    await tester.tap(find.text('Gửi phản ánh'));
    await tester.pumpAndSettle();
    expect(find.text('Đang nguy hiểm? Gọi 112'), findsOneWidget);
    final key = draftOf(env)!['key']! as String;
    expect(key, matches(RegExp(r'^[0-9a-f-]{36}$')));

    await tester.enterText(field('Mô tả sự việc'), 'Nước ngập');
    await tester.pump(const Duration(seconds: 1));
    await goTo(tester, '/them');
    await goTo(tester, '/them/phan-anh');
    expect(draftOf(env)!['key'], key);
    expect(draftOf(env)!['mo_ta'], 'Nước ngập');
    expect(find.text('Nước ngập'), findsOneWidget);
  });

  testWidgets('bấm Gửi khi thiếu: báo lỗi từng ô, không gửi', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await goTo(tester, '/them/phan-anh');
    await tester.enterText(field('Mô tả sự việc'), 'Cây đổ');
    await submit(tester);
    expect(find.text('Chọn loại sự việc.'), findsOneWidget);
    expect(find.text('Mô tả thêm một chút, ít nhất 10 ký tự.'), findsOneWidget);
    expect(find.text('Bật vị trí hoặc ghi địa điểm cụ thể.'), findsOneWidget);
    expect(env.api.postKeys, isEmpty);
  });

  testWidgets('dùng vị trí hiện tại: hiện giờ lấy và sai số, không cần mô tả địa điểm', (tester) async {
    phone(tester);
    final env = TestEnv(location: FakeLocation(position: nearKv2));
    await pumpApp(tester, env);
    await goTo(tester, '/them/phan-anh');
    await tester.tap(find.text('Dùng vị trí hiện tại'));
    await tester.pumpAndSettle();
    expect(env.location.requests, 1);
    expect(find.text('Đã lấy vị trí lúc 14:15, sai số 12 m'), findsOneWidget);
    await submit(tester);
    expect(find.text('Bật vị trí hoặc ghi địa điểm cụ thể.'), findsNothing);
  });

  testWidgets('gửi thành công: hiện mã, lưu vào Phản ánh của tôi, chỉ giữ ảnh thu nhỏ', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await fillForm(tester, env);
    expect(find.text('Đã chọn 2/4 ảnh. App nén ảnh trước khi gửi.'), findsOneWidget);
    final key = draftOf(env)!['key']! as String;
    await submit(tester);

    expect(find.text('Đã gửi phản ánh'), findsOneWidget);
    expect(env.api.postKeys, [key]);
    expect((env.api.postBodies.single! as Map)['anh'], ['$key/anh0.jpg', '$key/anh1.jpg']);
    // Trường gửi đi theo máy chủ; không có `website` (ô bẫy chặn bot của form web, có thì máy chủ từ chối).
    final fields = (env.api.postBodies.single! as Map)['fields']! as Map;
    expect(fields.keys, containsAll(['loai', 'noi_dung']));
    expect(fields.keys, isNot(contains('website')));
    expect(fields.keys, isNot(contains('mo_ta')));
    final sent = SentReport.fromJson(sentOf(env).single!);
    expect(find.text(sent.code), findsOneWidget);
    expect(sent.key, key);
    expect(sent.sentAt, env.api.serverNow); // giờ máy chủ nhận, không phải giờ máy (14:15)
    expect(sent.thumbs, ['$key/anh0_t.jpg', '$key/anh1_t.jpg']);
    expect(env.photos.files, {'$key/anh0_t.jpg', '$key/anh1_t.jpg'});
    expect(outboxOf(env), isEmpty);
    expect(draftOf(env), isNull);

    await tester.tap(find.text('Xem phản ánh của tôi'));
    await tester.pumpAndSettle();
    expect(find.text('Đã gửi (1)'), findsOneWidget);
    expect(find.text('Đã tiếp nhận'), findsOneWidget);

    // Mở form lần sau là phản ánh mới, khoá mới.
    await goTo(tester, '/them/phan-anh');
    expect(draftOf(env)!['key'], isNot(key));
  });

  testWidgets('gửi lúc mất mạng: lưu vào hàng chờ cùng khoá, Gửi ngay khi có mạng', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await fillForm(tester, env);
    final key = draftOf(env)!['key']! as String;
    env.api.offline = true;
    await submit(tester);

    expect(find.text('Đã lưu phản ánh.'), findsOneWidget);
    expect(find.text('Lưu lúc 14:15, 10/12 · kèm 2 ảnh'), findsOneWidget);
    expect(ReportForm.fromJson(outboxOf(env).single! as Json).key, key);
    expect(env.photos.files, hasLength(2)); // ảnh cỡ gửi được vẫn còn
    expect(draftOf(env), isNull);

    await openTab(tester, 'Thêm');
    expect(find.bySemanticsLabel('Phản ánh của tôi, 1 phản ánh chờ gửi'), findsOneWidget);
    await goTo(tester, '/them/phan-anh-cua-toi');
    expect(find.text('Danh sách chỉ lưu trên máy này.'), findsOneWidget);
    expect(find.text('Đang chờ gửi (1)'), findsOneWidget);
    expect(find.text('Lưu lúc 14:15, 10/12 · 2 ảnh. App sẽ tự gửi khi có mạng.'), findsOneWidget);

    env.api.offline = false;
    await tester.tap(find.text('Gửi ngay'));
    await tester.pumpAndSettle();
    expect(env.api.postKeys.toSet(), {key});
    expect(env.api.created, 1);
    expect(find.text('Đang chờ gửi (1)'), findsNothing);
    expect(find.text('Đã gửi (1)'), findsOneWidget);
    final code = SentReport.fromJson(sentOf(env).single!).code;
    expect(find.text('Đã gửi phản ánh, mã $code.'), findsOneWidget);
  });

  testWidgets('tắt app khi đang gửi: mở lại thì gửi tiếp đúng một lần, cùng khoá, cùng mã', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await fillForm(tester, env);
    final key = draftOf(env)!['key']! as String;

    // Máy chủ nhận và tạo phản ánh, nhưng mạng đứt trước khi app nhận được mã.
    env.api.loseResponse = true;
    await hideKeyboard(tester);
    await scrollTo(tester, find.widgetWithText(AppButton, 'Gửi phản ánh'));
    await tester.tap(find.widgetWithText(AppButton, 'Gửi phản ánh'));
    await tester.pump();
    await tester.pump();
    expect(find.bySemanticsLabel('Đang gửi…'), findsOneWidget);
    expect(ReportForm.fromJson(outboxOf(env).single! as Json).key, key);

    // Tắt app.
    await tester.pumpWidget(const SizedBox());
    env.api
      ..release()
      ..loseResponse = false;
    await tester.pumpAndSettle();
    expect(env.api.created, 1);
    expect(outboxOf(env), hasLength(1)); // lần chạy cũ không ghi gì sau khi đã tắt

    // Mở lại app: tự gửi lại với cùng khoá, máy chủ trả lại mã cũ.
    await pumpApp(tester, env, key: UniqueKey());
    expect(env.api.postKeys, [key, key]);
    expect(env.api.created, 1);
    expect(outboxOf(env), isEmpty);
    final sent = sentOf(env).map((j) => SentReport.fromJson(j!)).toList();
    expect(sent, hasLength(1));
    expect(sent.single.key, key);

    // Quay lại app thêm lần nữa: không còn gì để gửi.
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(env.api.postKeys, hasLength(2));
    expect(sentOf(env), hasLength(1));
  });

  testWidgets('tắt app sau khi đã lưu mã mà chưa kịp xoá khỏi hàng chờ: mở lại không gửi lại', (tester) async {
    phone(tester);
    final env = TestEnv();
    env.user.values[UserKey.outbox] = [queued('k-1')];
    env.user.values[UserKey.myReports] = [
      SentReport(code: 'ABCD2345', sentAt: DateTime(2026, 12, 8, 7, 40), key: 'k-1').toJson(),
    ];
    env.photos.files.addAll(['k-1/anh0.jpg', 'k-1/anh1.jpg']);
    await pumpApp(tester, env);
    expect(env.api.postKeys, isEmpty);
    expect(outboxOf(env), isEmpty);
    expect(env.photos.files, isEmpty);
  });

  testWidgets('máy chủ từ chối (422) khi người dùng bấm Gửi: báo lỗi ở ô, giữ bản nháp và khoá', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await fillForm(tester, env);
    final key = draftOf(env)!['key']! as String;
    env.api.postError = const ApiException(
      ApiErrorKind.rejected,
      status: 422,
      message: 'Máy chủ không nhận ảnh thứ 2.',
      errors: {'anh.1': 'Máy chủ không nhận ảnh thứ 2. Chọn ảnh khác rồi gửi lại.'},
    );
    await submit(tester);
    expect(find.text('Máy chủ không nhận ảnh thứ 2. Chọn ảnh khác rồi gửi lại.'), findsOneWidget);
    expect(draftOf(env)!['key'], key);
    expect(outboxOf(env), isEmpty);

    // Gửi lại: cùng khoá.
    env.api.postError = null;
    await submit(tester);
    expect(env.api.postKeys, [key, key]);
    expect(find.text('Đã gửi phản ánh'), findsOneWidget);
  });

  testWidgets('429 khi bấm Gửi: báo ngay, giữ bản nháp', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await fillForm(tester, env);
    final key = draftOf(env)!['key']! as String;
    env.api.postError = const ApiException(ApiErrorKind.rateLimited, status: 429);
    await submit(tester);
    expect(find.text('Bạn vừa gửi nhiều phản ánh. Thử lại sau ít phút.'), findsOneWidget);
    expect(draftOf(env)!['key'], key);
    expect(outboxOf(env), isEmpty);
  });

  testWidgets('hàng chờ tự gửi bị từ chối: thẻ Chưa gửi được, Sửa mở lại form với cùng khoá', (tester) async {
    phone(tester);
    final env = TestEnv();
    env.user.values[UserKey.outbox] = [queued('k-9', type: 'nha-hu-hai')];
    env.photos.files.addAll(['k-9/anh0.jpg', 'k-9/anh1.jpg']);
    env.api.postError = const ApiException(
      ApiErrorKind.rejected,
      status: 422,
      message: 'Máy chủ không nhận ảnh thứ 2.',
      errors: {'anh.1': 'Máy chủ không nhận ảnh thứ 2. Chọn ảnh khác rồi gửi lại.'},
    );
    await pumpApp(tester, env);
    expect(env.api.postKeys, ['k-9']);
    await goTo(tester, '/them/phan-anh-cua-toi');
    expect(find.text('Chưa gửi được (1)'), findsOneWidget);
    expect(find.text('Máy chủ không nhận ảnh thứ 2. Chọn ảnh khác rồi gửi lại.'), findsOneWidget);
    expect(find.text('Gửi ngay'), findsNothing);

    await tester.tap(find.text('Sửa'));
    await tester.pumpAndSettle();
    expect(find.text('Gửi phản ánh'), findsWidgets);
    expect(draftOf(env)!['key'], 'k-9');
    expect(outboxOf(env), isEmpty);
    expect(find.text('Máy chủ không nhận ảnh thứ 2. Chọn ảnh khác rồi gửi lại.'), findsOneWidget);
  });

  testWidgets('Xoá phản ánh chưa gửi: hỏi lại, xoá cả ảnh', (tester) async {
    phone(tester);
    final env = TestEnv(api: RecordedApi(offline: true));
    env.user.values[UserKey.outbox] = [queued('k-2')];
    env.photos.files.addAll(['k-2/anh0.jpg', 'k-2/anh1.jpg']);
    await pumpApp(tester, env);
    await goTo(tester, '/them/phan-anh-cua-toi');
    await tester.tap(find.text('Xoá'));
    await tester.pumpAndSettle();
    expect(find.text('Xoá phản ánh chưa gửi?'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, 'Xoá').last);
    await tester.pumpAndSettle();
    expect(outboxOf(env), isEmpty);
    expect(env.photos.files, isEmpty);
    expect(find.text('Bạn chưa gửi phản ánh nào.'), findsOneWidget);
  });

  testWidgets('Phản ánh của tôi: trạng thái từ máy chủ; tra mã khác; chi tiết có mốc và trả lời', (tester) async {
    phone(tester);
    final env = TestEnv();
    env.user.values[UserKey.myReports] = fixtureSentReports();
    await pumpApp(tester, env);
    await goTo(tester, '/them/phan-anh-cua-toi');
    expect(find.text('Đã gửi (4)'), findsOneWidget);
    for (final s in ['Đã tiếp nhận', 'Đang xử lý', 'Đã xử lý', 'Không xử lý']) {
      await scrollTo(tester, find.text(s));
      expect(find.text(s), findsOneWidget);
    }
    expect(find.text('Cây đổ điện đứt · 05/12'), findsOneWidget);

    await goTo(tester, '/them/phan-anh-cua-toi');
    await tester.enterText(find.byType(TextField).first, 'abc');
    await tester.tap(find.text('Tra cứu'));
    await tester.pumpAndSettle();
    expect(find.text('Mã phản ánh gồm 8 chữ và số, ví dụ K7P2QX9M.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'k7p2qx9m');
    await tester.tap(find.text('Tra cứu'));
    await tester.pumpAndSettle();
    expect(find.text('K7P2QX9M'), findsOneWidget);
    expect(find.text('Trả lời của xã'), findsOneWidget);
    expect(find.text('16:40, 07/12'), findsOneWidget); // mốc Đã xử lý lấy giờ cập nhật cuối
    expect(find.text('09:12, 05/12'), findsOneWidget); // mốc Đã tiếp nhận lấy giờ gửi
    // Không gửi từ máy này: không có ảnh, chỉ có địa điểm.
    expect(find.text('Thôn Vũ Loan · đường liên xóm, gần cầu tràn'), findsOneWidget);
  });

  testWidgets('ngày gửi lưu trên máy theo giờ máy chủ; đang tải và mất mạng vẫn hiện ngày đó', (tester) async {
    phone(tester);
    final env = TestEnv();
    // Bản lưu cũ chỉ có mã: lần tra đầu tiên điền giờ gửi và loại từ máy chủ.
    env.user.values[UserKey.myReports] = [const SentReport(code: 'K7P2QX9M').toJson()];
    await pumpApp(tester, env);
    await goTo(tester, '/them/phan-anh-cua-toi');
    final saved = SentReport.fromJson(sentOf(env).single!);
    expect(saved.sentAt!.isAtSameMomentAs(DateTime.parse('2026-12-05T09:12:00+07:00')), isTrue);
    expect(saved.type!.name, 'Cây đổ điện đứt');

    // Mở lại khi mất mạng, chưa có bản lưu của lần tra: thẻ vẫn có loại và ngày gửi.
    final env2 = TestEnv(api: RecordedApi(offline: true));
    env2.user.values[UserKey.myReports] = sentOf(env);
    await pumpApp(tester, env2, key: UniqueKey());
    await goTo(tester, '/them/phan-anh-cua-toi');
    expect(find.text('Cây đổ điện đứt · 05/12'), findsOneWidget);
  });

  testWidgets('phản ánh Không xử lý: chỉ 2 mốc, không có Đang xử lý', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await goTo(tester, '/them/phan-anh-cua-toi/M2XK7RQE');
    expect(find.text('Đang xử lý'), findsNothing);
    expect(find.text('Đã tiếp nhận'), findsOneWidget); // mốc 1, giờ gửi
    expect(find.text('10:30, 20/11'), findsOneWidget);
    expect(find.text('Không xử lý'), findsNWidgets(2)); // nhãn trạng thái và mốc 2, giờ cập nhật cuối
    expect(find.text('09:00, 21/11'), findsOneWidget);
  });

  testWidgets('tự gửi gặp 429: đợi đúng Retry-After, quay lại app trong lúc đợi cũng không gửi', (tester) async {
    phone(tester);
    final env = TestEnv();
    env.user.values[UserKey.outbox] = [queued('k-3')];
    env.photos.files.addAll(['k-3/anh0.jpg', 'k-3/anh1.jpg']);
    env.api.postError = const ApiException(ApiErrorKind.rateLimited, status: 429, retryAfter: Duration(minutes: 3));
    await pumpApp(tester, env);
    expect(env.api.postKeys, ['k-3']);
    env.api.postError = null;

    await tester.pump(const Duration(minutes: 1)); // không thử lại sau 1 phút
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump(const Duration(seconds: 90));
    expect(env.api.postKeys, ['k-3']);

    await tester.pump(const Duration(seconds: 31)); // đủ 3 phút
    await tester.pumpAndSettle();
    expect(env.api.postKeys, ['k-3', 'k-3']);
    expect(outboxOf(env), isEmpty);
  });

  testWidgets('ảnh nén vào thư mục tạm, chuyển xong mới ghi bản nháp và vẽ ô ảnh; mở app thì dọn thư mục tạm', (
    tester,
  ) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    expect(env.photos.sweeps, 1);
    final commits = <String>[];
    env.photos.onCommit = (name) {
      commits.add(name);
      expect((draftOf(env)!['anh']! as List), isNot(contains(name)), reason: 'chưa chuyển xong thì chưa ghi bản nháp');
      expect(find.byWidgetPredicate((w) => w is ReportPhoto && w.name == name), findsNothing, reason: 'chưa vẽ ô ảnh');
    };
    await fillForm(tester, env);
    expect(commits, hasLength(2));
    final key = draftOf(env)!['key']! as String;
    expect(draftOf(env)!['anh'], ['$key/anh0.jpg', '$key/anh1.jpg']);
    expect(env.photos.files, {'$key/anh0.jpg', '$key/anh1.jpg'});
  });

  testWidgets('tắt app sau khi ghi bản nháp mà ảnh chưa kịp chuyển: mở form thì bỏ ảnh đó', (tester) async {
    phone(tester);
    final env = TestEnv();
    env.user.values[UserKey.draft] = ReportForm(key: 'k-5', photos: ['k-5/anh0.jpg', 'k-5/anh1.jpg']).toJson();
    env.photos.files.add('k-5/anh0.jpg'); // ảnh thứ hai còn nằm trong thư mục tạm
    await pumpApp(tester, env);
    await goTo(tester, '/them/phan-anh');
    expect(draftOf(env)!['anh'], ['k-5/anh0.jpg']);
    expect(find.text('Đã chọn 1/4 ảnh. App nén ảnh trước khi gửi.'), findsOneWidget);
  });

  for (final path in ['/them/phan-anh-xong?ma=R8MQ4TZH', '/them/phan-anh-da-luu?luc=2026-12-08T16:52:00&anh=2']) {
    testWidgets('màn kết quả $path: hai nút ghim ở đáy, thấy ngay ở cỡ chữ 200% có dải bản thử', (tester) async {
      phone(tester, scale: 2);
      await pumpApp(tester, TestEnv()..demo = true);
      await goTo(tester, path);
      final tabTop = tester.getTopLeft(find.byType(AppTabBar)).dy;
      for (final label in ['Xem phản ánh của tôi', 'Về Trang chủ']) {
        final b = find.widgetWithText(AppButton, label);
        expect(b.hitTestable(), findsOneWidget, reason: label);
        expect(tester.getBottomLeft(b).dy, lessThanOrEqualTo(tabTop), reason: '$label nằm trên thanh tab');
      }
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('cỡ chữ ${(scale * 100).round()}%: mã phản ánh luôn một dòng, vừa chiều ngang', (tester) async {
      phone(tester, height: 1600, scale: scale);
      await pumpApp(tester, TestEnv());
      final screen = tester.view.physicalSize.width / tester.view.devicePixelRatio;
      // Màn Đã gửi phản ánh.
      await goTo(tester, '/them/phan-anh-xong?ma=R8MQ4TZH');
      final sent = find.byType(SelectableText);
      expect(tester.getSize(sent).height, lessThan(_line(AppText.reportCode, scale) * 1.5), reason: 'một dòng');
      expect(tester.getRect(sent).right, lessThanOrEqualTo(screen));
      // Chi tiết phản ánh.
      await goTo(tester, '/them/phan-anh-cua-toi/K7P2QX9M');
      final detail = find.text('K7P2QX9M');
      expect(tester.getSize(detail).height, lessThan(_line(AppText.reportCodeMd, scale) * 1.5), reason: 'một dòng');
      expect(tester.getRect(detail).right, lessThanOrEqualTo(screen));
    });
  }

  testWidgets('tra mã không có: báo không tìm thấy', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await goTo(tester, '/them/phan-anh-cua-toi/ZZZZ2222');
    expect(find.text('Không tìm thấy phản ánh có mã ZZZZ2222. Kiểm tra lại mã rồi tra lại.'), findsOneWidget);
  });

  testWidgets('chưa gửi gì: câu trống và nút Gửi phản ánh', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await goTo(tester, '/them/phan-anh-cua-toi');
    expect(find.text('Bạn chưa gửi phản ánh nào.'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, 'Gửi phản ánh'));
    await tester.pumpAndSettle();
    expect(find.text('Đang nguy hiểm? Gọi 112'), findsOneWidget);
  });

  for (final path in ['/them/phan-anh', '/them/phan-anh-cua-toi', '/them/phan-anh-cua-toi/K7P2QX9M']) {
    testWidgets('cỡ chữ 200%: $path không vỡ bố cục', (tester) async {
      phone(tester, scale: 2);
      final env = TestEnv();
      env.user.values[UserKey.outbox] = [
        queued('k-1'),
        queued('k-2', type: 'nha-hu-hai', error: 'x', fieldErrors: {'anh.1': 'Máy chủ không nhận ảnh thứ 2.'}),
      ];
      env.user.values[UserKey.myReports] = [fixtureSentReports()[2]];
      env.api.offline = true;
      await pumpApp(tester, env);
      env.api.offline = false;
      await goTo(tester, path);
      await scrollThrough(tester, times: 10);
    });
  }
}

/// Chiều cao một dòng của [style] ở cỡ chữ [scale].
double _line(TextStyle style, double scale) => style.fontSize! * style.height! * scale;
