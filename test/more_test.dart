import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/widgets/app_button.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/features/about/about_page.dart';
import 'package:pcttcuongloi/features/assistant/domain/chat.dart';
import 'package:pcttcuongloi/features/assistant/presentation/assistant_page.dart' show fallbackNote;
import 'package:pcttcuongloi/features/catalog/domain/areas.dart';
import 'package:pcttcuongloi/features/emergency/emergency_sheet.dart';
import 'package:pcttcuongloi/features/home/presentation/home_weather_card.dart';
import 'package:pcttcuongloi/features/onboarding/presentation/onboarding_page.dart';
import 'package:pcttcuongloi/features/permissions/permission_page.dart';

import 'report_test.dart' show goTo, hideKeyboard, tapText;
import 'support/fakes.dart';
import 'support/harness.dart';

/// Trong vùng xóm Bản Cằm của lớp `xom` ghi từ máy chủ (test/data/xom.geojson): chỗ điểm thời tiết "Thôn Bản Cằm".
const inHamlet2 = (lat: 22.28569, lon: 106.1594);

/// Thôn trong danh mục (dữ liệu giả theo danh mục thật), trùng tên vùng của lớp xom.geojson.
const naPai = 'Bản Cằm';
const khuoiCung = 'Bản Pìn';

Map<Object?, Object?> settingsOf(TestEnv env) => env.user.values[UserKey.settings]! as Map;

AppButton button(String label) =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == label).evaluate().single.widget as AppButton;

void main() {
  setUpAll(loadFonts);

  group('thôn chứa vị trí', () {
    Map<String, Object?> square(int id, double x, double y, {List<List<double>>? hole}) => {
      'properties': {'id': id, 'ten': 'Xóm $id'},
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [
            [x, y],
            [x + 1, y],
            [x + 1, y + 1],
            [x, y + 1],
            [x, y],
          ],
          ?hole,
        ],
      },
    };

    test('trong vùng, ngoài mọi vùng, trong lỗ, MultiPolygon', () {
      final g = {
        'features': [
          square(
            1,
            0,
            0,
            hole: [
              [0.4, 0.4],
              [0.6, 0.4],
              [0.6, 0.6],
              [0.4, 0.6],
              [0.4, 0.4],
            ],
          ),
          {
            'properties': {'id': 2, 'ten': 'Xóm 2'},
            'geometry': {
              'type': 'MultiPolygon',
              'coordinates': [
                (square(0, 5, 5)['geometry']! as Map)['coordinates'],
                (square(0, 8, 8)['geometry']! as Map)['coordinates'],
              ],
            },
          },
        ],
      };
      // Xóm theo tên (`ten`), không theo id.
      expect(hamletNameAt(g, (lat: 0.2, lon: 0.2)), 'Xóm 1');
      expect(hamletNameAt(g, (lat: 0.5, lon: 0.5)), isNull, reason: 'trong lỗ');
      expect(hamletNameAt(g, (lat: 8.5, lon: 8.5)), 'Xóm 2');
      expect(hamletNameAt(g, (lat: 3, lon: 3)), isNull);
    });
  });

  test('phiên bản trên màn Giới thiệu khớp pubspec.yaml', () {
    final v = RegExp(r'^version: ([\d.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!;
    expect(appVersion, v.group(1));
  });

  group('lần mở đầu', () {
    testWidgets('chọn thôn, cho phép vị trí: lưu thôn, điểm thời tiết, không hỏi lại lần sau', (tester) async {
      phone(tester);
      final env = TestEnv()..firstRun = true;
      await pumpApp(tester, env);
      expect(find.text('Chọn thôn của bạn'), findsOneWidget);
      expect(find.text('Bước 1/2'), findsOneWidget);
      expect(find.byType(AppTabBar), findsNothing);
      expect(button('Tiếp tục').onPressed, isNull, reason: 'chưa chọn thôn');

      await tester.tap(find.text(naPai));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.text('Bước 2/2'), findsOneWidget);
      expect(find.text('Tìm khu sơ tán gần bạn'), findsOneWidget);
      expect(env.location.requests, 0, reason: 'chưa bấm Cho phép thì chưa hỏi hệ điều hành');

      await tester.tap(find.text('Cho phép'));
      await tester.pumpAndSettle();
      expect(env.location.requests, 1);
      expect(find.byType(AppTabBar), findsOneWidget, reason: 'xong thì vào Trang chủ');
      expect(env.user.values[UserKey.hamlet], naPai, reason: 'lưu thôn theo tên');
      expect(settingsOf(env)['da_mo_lan_dau'], isTrue);
      // Điểm thời tiết cùng tên thôn ("Thôn Bản Cằm", id 18) là điểm mặc định.
      expect(settingsOf(env)['diem_thoi_tiet'], 18, reason: 'thôn là điểm thời tiết mặc định');
      expect(await isFirstRun(env.user), isFalse);
    });

    testWidgets('Trang chủ ngay sau lần mở đầu: thời tiết là điểm của thôn, số liệu đã lưu để dùng khi mất mạng', (
      tester,
    ) async {
      phone(tester);
      final env = TestEnv()..firstRun = true;
      await pumpApp(tester, env);
      await tester.tap(find.text(naPai));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();

      expect(find.byType(AppTabBar), findsOneWidget);
      final card = find.byType(HomeWeatherCard);
      expect(
        find.descendant(of: card, matching: find.text('Thôn Bản Cằm')),
        findsOneWidget,
        reason: 'không cần mở lại app',
      );
      expect(find.descendant(of: card, matching: find.text('Toàn xã')), findsNothing);
      expect(env.api.calls, contains('/api/thoi-tiet?diem=18'));

      // Mở lại app khi mất mạng: thẻ thời tiết dùng số liệu đã lưu của Thôn Bản Cằm, không báo lỗi.
      env.api.offline = true;
      await pumpApp(tester, env);
      expect(find.descendant(of: card, matching: find.text('Thôn Bản Cằm')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Thử lại')), findsNothing);
    });

    testWidgets('Dùng vị trí của tôi: tự chọn thôn chứa vị trí, bỏ qua bước vị trí vì đã có quyền', (tester) async {
      phone(tester);
      final env = TestEnv(location: FakeLocation(position: inHamlet2))..firstRun = true;
      await pumpApp(tester, env);
      await tester.tap(find.text('Dùng vị trí của tôi'));
      await tester.pumpAndSettle();
      expect(env.prompts.single.permission, AppPermission.location, reason: 'màn giải thích trước hộp thoại');
      expect(button('Tiếp tục').onPressed, isNotNull, reason: 'đã tự chọn thôn');

      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.text('Bước 2/2'), findsNothing);
      expect(find.byType(AppTabBar), findsOneWidget);
      expect(env.user.values[UserKey.hamlet], naPai);
    });

    testWidgets('ở ngoài xã: báo và để người dùng chọn tay', (tester) async {
      phone(tester);
      final env = TestEnv(location: FakeLocation(position: outsideCommune))..firstRun = true;
      await pumpApp(tester, env);
      await tester.tap(find.text('Dùng vị trí của tôi'));
      await tester.pumpAndSettle();
      expect(find.text('Bạn đang ở ngoài xã Cường Lợi'), findsOneWidget);
      expect(button('Tiếp tục').onPressed, isNull);
    });

    testWidgets('bấm Để sau ở màn giải thích: không hỏi hệ điều hành, không báo gì thêm', (tester) async {
      phone(tester);
      final env = TestEnv(location: FakeLocation(position: inHamlet2))
        ..firstRun = true
        ..allowPermission = false;
      await pumpApp(tester, env);
      await tester.tap(find.text('Dùng vị trí của tôi'));
      await tester.pumpAndSettle();
      expect(env.prompts, hasLength(1));
      expect(env.location.requests, 0);
      expect(find.textContaining('ngoài xã'), findsNothing);
    });

    testWidgets('bỏ qua cả hai bước: vào Trang chủ, không lưu thôn', (tester) async {
      phone(tester);
      final env = TestEnv()..firstRun = true;
      await pumpApp(tester, env);
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      expect(find.text('Bước 2/2'), findsOneWidget);
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      expect(find.byType(AppTabBar), findsOneWidget);
      expect(env.user.values[UserKey.hamlet], isNull);
      expect(settingsOf(env)['da_mo_lan_dau'], isTrue);
      expect(env.location.requests, 0);
    });

    testWidgets('đã từ chối vị trí hẳn: bước 2 có nút Mở cài đặt', (tester) async {
      phone(tester);
      final env = TestEnv(location: FakeLocation(state: LocationAccess.deniedForever))..firstRun = true;
      await pumpApp(tester, env);
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      expect(find.text('Mở cài đặt'), findsOneWidget);
      expect(find.text('Cho phép'), findsNothing);
    });
  });

  group('màn xin quyền', () {
    testWidgets('vị trí trong form phản ánh: màn giải thích phủ thanh tab, Cho phép mới hỏi hệ điều hành', (
      tester,
    ) async {
      phone(tester);
      final env = TestEnv(location: FakeLocation(position: nearKv2))..realPermissionPage = true;
      await pumpApp(tester, env);
      await goTo(tester, '/them/phan-anh');
      await tapText(tester, 'Dùng vị trí hiện tại');
      expect(find.text('Tìm khu sơ tán gần bạn'), findsOneWidget);
      expect(find.byType(AppTabBar).hitTestable(), findsNothing);
      expect(env.location.requests, 0);

      await tester.tap(find.text('Cho phép'));
      await tester.pumpAndSettle();
      expect(env.location.requests, 1);
      expect(find.text('Tìm khu sơ tán gần bạn'), findsNothing);
    });

    testWidgets('Để sau: không hỏi hệ điều hành', (tester) async {
      phone(tester);
      final env = TestEnv(location: FakeLocation(position: nearKv2))..realPermissionPage = true;
      await pumpApp(tester, env);
      await goTo(tester, '/them/phan-anh');
      await tapText(tester, 'Dùng vị trí hiện tại');
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      expect(env.location.requests, 0);
      expect(find.text('Chưa có quyền vị trí. Ghi địa điểm cụ thể bên dưới.'), findsOneWidget);
    });

    testWidgets('iOS: máy ảnh có màn giải thích lần đầu; đã từ chối thì màn Mở cài đặt', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      await goTo(tester, '/them/phan-anh');

      await tapText(tester, 'Chụp ảnh');
      expect(env.prompts.single, (permission: AppPermission.camera, blocked: false));
      expect(env.photos.picks, 1);

      await tapText(tester, 'Chụp ảnh');
      expect(env.prompts, hasLength(1), reason: 'chỉ giải thích lần đầu');
      expect(env.photos.picks, 2);

      // Hệ điều hành báo đã từ chối: không hỏi lại được, chỉ còn mở cài đặt.
      env.photos.pickError = PlatformException(code: 'camera_access_denied');
      await tapText(tester, 'Chụp ảnh');
      expect(env.prompts.last, (permission: AppPermission.camera, blocked: true));

      // Thư viện ảnh không cần quyền: không có màn giải thích.
      env.photos.pickError = null;
      await tapText(tester, 'Thư viện');
      expect(env.prompts, hasLength(2));
    });

    testWidgets('Android: máy ảnh không có màn giải thích', (tester) async {
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      await goTo(tester, '/them/phan-anh');
      await tapText(tester, 'Chụp ảnh');
      expect(env.prompts, isEmpty);
      expect(env.photos.picks, 1);
    });
  });

  group('tab Thêm', () {
    testWidgets('đủ mục, ẩn Cài đặt thông báo; đổi thôn', (tester) async {
      phone(tester);
      final env = TestEnv();
      env.user.values[UserKey.hamlet] = naPai;
      await pumpApp(tester, env);
      await openTab(tester, 'Thêm');
      for (final label in [
        'Gửi phản ánh',
        'Phản ánh của tôi',
        'Hỏi trợ lý AI',
        'Cẩm nang ứng phó',
        'Thư viện ảnh',
        'Video',
        'Giới thiệu',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Cài đặt thông báo'), findsNothing);
      expect(find.text('Gọi trực ban xã'), findsNothing, reason: 'danh mục chưa có số trực ban');
      expect(find.text(naPai), findsOneWidget);

      await tester.tap(find.text('Đổi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(khuoiCung));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Thôn của bạn'), findsOneWidget);
      expect(find.text(khuoiCung), findsOneWidget);
      expect(env.user.values[UserKey.hamlet], khuoiCung);
    });

    testWidgets('có số trực ban dạng {so, nhan} thì hiện nút Gọi trực ban xã', (tester) async {
      phone(tester);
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
      await pumpApp(tester, env);
      await openTab(tester, 'Thêm');
      expect(find.bySemanticsLabel('Gọi trực ban xã, số 02083123456'), findsOneWidget);
    });

    testWidgets('có số trực ban dạng chuỗi thì cũng hiện nút Gọi trực ban xã', (tester) async {
      phone(tester);
      final catalog = await RecordedApi().get('/api/danh-muc') as Map<String, Object?>;
      final env = TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/danh-muc': {...catalog, 'so_truc_ban': '02083123456'},
          },
        ),
      );
      await pumpApp(tester, env);
      await openTab(tester, 'Thêm');
      expect(find.bySemanticsLabel('Gọi trực ban xã, số 02083123456'), findsOneWidget);
    });

    testWidgets('Cài đặt thông báo (ẩn): tắt cảnh báo cấp 2 và 3 phải xác nhận', (tester) async {
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      await goTo(tester, '/them/cai-dat-thong-bao');
      await tester.tap(find.text('Cảnh báo cấp 2 và 3'));
      await tester.pumpAndSettle();
      expect(find.text('Bạn sẽ không nhận cảnh báo nguy hiểm. Vẫn tắt?'), findsOneWidget);
      await tester.tap(find.text('Giữ bật'));
      await tester.pumpAndSettle();
      expect(env.user.values[UserKey.settings], isNull);

      await tester.tap(find.text('Cảnh báo cấp 2 và 3'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vẫn tắt'));
      await tester.pumpAndSettle();
      expect((settingsOf(env)['thong_bao']! as Map)['cap23'], isFalse);

      await tapText(tester, 'Tin mới');
      expect((settingsOf(env)['thong_bao']! as Map)['tin_moi'], isTrue, reason: 'các mục khác không hỏi lại');
    });
  });

  group('Hỏi trợ lý AI', () {
    testWidgets('câu gợi ý theo thôn; trả lời ghi rõ Trợ lý AI; lượt sau gửi kèm lịch sử', (tester) async {
      phone(tester);
      final env = TestEnv();
      env.user.values[UserKey.hamlet] = naPai;
      await pumpApp(tester, env);
      await goTo(tester, '/them/tro-ly');
      expect(find.text('Trợ lý AI có thể trả lời sai. Khi nguy hiểm, gọi 112.', findRichText: true), findsOneWidget);

      await tester.tap(find.text('Đêm nay ở $naPai có rét hại không?'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Có. Theo bản tin cảnh báo'), findsOneWidget);
      expect(find.text('Trợ lý AI · 14:15'), findsOneWidget); // máy chủ không gửi giờ: giờ app nhận câu trả lời
      // Danh sách đảo chiều: lượt mới nhất sát ô nhập, kéo xuống mới thấy dòng ngày ở đầu.
      await tester.drag(find.byType(ListView).hitTestable(), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(find.text('Hôm nay, 10/12'), findsOneWidget);
      expect(env.api.postBodies.last, {'cau_hoi': 'Đêm nay ở $naPai có rét hại không?', 'lich_su': <Object>[]});
      // Nguồn đánh số ở cuối câu trả lời.
      expect(find.text('[1] Bản tin cảnh báo rét hại, phát 11:30 08/12 · thời tiết cập nhật 16:45'), findsOneWidget);

      await tester.enterText(find.byType(TextField).hitTestable(), 'Có được đốt than sưởi trong phòng không?');
      await tester.pump(); // nút gửi bật lên khi ô có chữ
      await tester.tap(find.bySemanticsLabel('Gửi câu hỏi'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Không nên.'), findsOneWidget);
      final body = env.api.postBodies.last! as Map;
      // Lịch sử dạng {role, content}: mỗi lượt cũ là một câu hỏi và một câu trả lời.
      expect(body['lich_su'], [
        {'role': 'user', 'content': 'Đêm nay ở $naPai có rét hại không?'},
        {'role': 'assistant', 'content': startsWith('Có. Theo bản tin cảnh báo')},
      ]);
      expect(find.text('Trợ lý AI · 14:15'), findsWidgets, reason: 'câu trả lời mới cũng ghi rõ Trợ lý AI');
    });

    testWidgets('hội thoại ngắn: dòng Thêm sát thanh tiêu đề, kể cả khi ô nhập được chọn và bàn phím mở', (
      tester,
    ) async {
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      await goTo(tester, '/them/tro-ly');
      final back = find.bySemanticsLabel('Quay lại Thêm');
      final top = tester.getTopLeft(back).dy;

      await tester.enterText(find.byType(TextField).hitTestable(), 'Hỏi gì đó');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Gửi câu hỏi'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tôi chưa có thông tin'), findsOneWidget, reason: 'câu trả lời ngắn');
      expect(tester.getTopLeft(back).dy, top, reason: 'không có dải trống trên dòng Thêm');

      // Ô nhập đang được chọn, bàn phím mở: lượt mới nhất vẫn nằm sát ô nhập, ô nhập không bị che.
      await tester.showKeyboard(find.byType(TextField).hitTestable());
      tester.view.viewInsets = FakeViewPadding(bottom: 280 * tester.view.devicePixelRatio);
      await tester.pumpAndSettle();
      final field = tester.getRect(find.byType(TextField).hitTestable());
      expect(field.bottom, lessThanOrEqualTo(720 - 280));
      expect(tester.getRect(find.text('Chưa đúng')).bottom, lessThan(field.top));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(back).dy, top);
    });

    testWidgets('mất mạng: báo dưới câu hỏi, Thử lại; đánh giá một lần', (tester) async {
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      await goTo(tester, '/them/tro-ly');
      env.api.offline = true;
      await tester.tap(find.text('Khu sơ tán gần nhà tôi ở đâu?'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa gửi được câu hỏi. Kiểm tra kết nối mạng.'), findsOneWidget);
      expect(find.text('Hữu ích'), findsNothing);

      env.api.offline = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.textContaining('khu sơ tán gần nhất'), findsOneWidget);

      await tester.tap(find.text('Hữu ích'));
      await tester.pumpAndSettle();
      expect(find.text('Cảm ơn bạn đã góp ý.'), findsOneWidget);
      expect(env.api.postBodies.last, containsPair('danh_gia', 1));
      final posts = env.api.postBodies.length;
      await tester.tap(find.text('Chưa đúng'));
      await tester.pumpAndSettle();
      expect(env.api.postBodies, hasLength(posts), reason: 'đã đánh giá rồi');
    });

    testWidgets('danh_ba hiện thành dòng chạm để gọi; che_do du-phong thêm dòng tạm nghỉ', (tester) async {
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      final launched = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          launched.add(call.arguments);
          return true;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          null,
        ),
      );
      await goTo(tester, '/them/tro-ly');
      await tester.enterText(find.byType(TextField).hitTestable(), 'Thấy dấu hiệu sạt lở thì làm gì?');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Gửi câu hỏi'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Gọi 112, Cứu nạn cứu hộ'), findsOneWidget);
      expect(find.bySemanticsLabel('Gọi 115, Cấp cứu y tế'), findsOneWidget);
      expect(find.text(fallbackNote), findsNothing, reason: 'che_do ai');
      await tester.tap(find.bySemanticsLabel('Gọi 115, Cấp cứu y tế'));
      await tester.pumpAndSettle();
      expect(launched.toString(), contains('tel:115'));

      await tester.enterText(find.byType(TextField).hitTestable(), 'Hỏi gì đó');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Gửi câu hỏi'));
      await tester.pumpAndSettle();
      expect(find.text(fallbackNote), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Tôi chưa có thông tin.*$fallbackNote')), findsOneWidget);
    });

    test('Answer đọc danh_ba: bỏ mục thiếu số, số hiển thị ưu tiên dien_thoai', () {
      final a = Answer.fromJson({
        'id': 1,
        'tra_loi': 'x',
        'che_do': 'du-phong',
        'danh_ba': [
          {'ten': 'Trực ban xã', 'dien_thoai': '0208 3123 456', 'tel': '02083123456'},
          {'ten': 'Chỉ có tel', 'tel': '113'},
          {'ten': 'Không có số'},
        ],
      }, time: DateTime(2026));
      expect(a.fallback, isTrue);
      expect(a.contacts, [(number: '0208 3123 456', name: 'Trực ban xã'), (number: '113', name: 'Chỉ có tel')]);
    });

    testWidgets('số dài: tên trên số dưới, gọi bỏ dấu cách', (tester) async {
      phone(tester);
      final launched = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          launched.add(call.arguments);
          return true;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          null,
        ),
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: EmergencyList(numbers: [(number: '0208 3123 456', name: 'Trực ban xã')])),
        ),
      );
      expect(
        tester.getTopLeft(find.text('Trực ban xã')).dy,
        lessThan(tester.getTopLeft(find.text('0208 3123 456')).dy),
      );
      await tester.tap(find.bySemanticsLabel('Gọi 0208 3123 456, Trực ban xã'));
      await tester.pumpAndSettle();
      expect(launched.toString(), contains('tel:02083123456'));
    });

    testWidgets('chạm dòng 112: mở trình gọi (máy test không có thì báo bấm số)', (tester) async {
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      final launched = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          launched.add(call.arguments);
          return false; // máy không có ứng dụng gọi điện
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          null,
        ),
      );
      await goTo(tester, '/them/tro-ly');
      await scrollTo(tester, find.bySemanticsLabel(RegExp('Chạm để gọi 112')));
      await tester.tap(find.bySemanticsLabel(RegExp('Chạm để gọi 112')));
      await tester.pumpAndSettle();
      expect(launched.toString(), contains('tel:112'));
      expect(find.text('Không mở được ứng dụng gọi điện. Hãy bấm số 112 trên máy.'), findsOneWidget);
    });
  });

  group('Ảnh và video', () {
    testWidgets('album → ảnh trong album → xem toàn màn hình', (tester) async {
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      await openTab(tester, 'Thêm');
      await tester.tap(find.text('Thư viện ảnh'));
      await tester.pumpAndSettle();
      expect(find.text('Ảnh và video'), findsOneWidget);
      await tester.tap(find.text('Diễn tập ứng phó sạt lở đất tại Thôn Bản Cằm năm 2026'));
      await tester.pumpAndSettle();
      expect(find.text('24 ảnh · đăng 04/12/2026'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Ảnh 1 trên 24, xem toàn màn hình'));
      await tester.pumpAndSettle();
      expect(find.text('1/24'), findsOneWidget);
      expect(find.byType(AppTabBar).hitTestable(), findsNothing);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('2/24'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Đóng'));
      await tester.pumpAndSettle();
      expect(find.text('24 ảnh · đăng 04/12/2026'), findsOneWidget);
    });

    testWidgets('dòng Video mở thẳng thẻ Video', (tester) async {
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      await openTab(tester, 'Thêm');
      await tester.tap(find.text('Video'));
      await tester.pumpAndSettle();
      expect(find.text('Phòng chống rét cho trâu bò'), findsOneWidget);
    });

    testWidgets('video có phân trang: tải tiếp khi trang < so_trang, hết trang thì thôi', (tester) async {
      phone(tester);
      Map<String, Object?> video(int i) => {
        'id': i,
        'tieu_de': 'Video số $i',
        'mo_ta': null,
        'ngay': '2026-12-0${1 + i % 8}',
        'youtube_id': 'vid$i',
        'anh': 'https://i.ytimg.com/vi/vid$i/hqdefault.jpg',
      };
      final env = TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/video': {
              'items': [video(1)],
              'trang': 1,
              'so_trang': 3,
              'tong': 4,
            },
            '/api/video?trang=2': {
              'items': [video(2), video(3)],
              'trang': 2,
              'so_trang': 3,
              'tong': 4,
            },
            '/api/video?trang=3': {
              'items': [video(4)],
              'trang': 3,
              'so_trang': 3,
              'tong': 4,
            },
          },
        ),
      );
      await pumpApp(tester, env);
      await goTo(tester, '/them/anh-video?tab=video');
      // Chưa cuộn: trang đầu ngắn (còn dưới 600 điểm ảnh tới cuối) nên tải trang 2 ngay.
      expect(env.api.calls, contains('/api/video?trang=2'));
      expect(env.api.calls, isNot(contains('/api/video?trang=3')), reason: 'trang 2 đủ dài, chờ cuộn');
      await scrollTo(tester, find.text('Video số 4'));
      expect(env.api.calls.where((c) => c == '/api/video?trang=2'), hasLength(1));
      expect(env.api.calls.where((c) => c == '/api/video?trang=3'), hasLength(1));
      expect(env.api.calls.where((c) => c.contains('trang=4')), isEmpty); // hết trang thì thôi
      expect(find.text('02/12/2026 · YouTube'), findsOneWidget); // ngày YYYY-MM-DD, không có giờ
    });

    testWidgets('mất mạng, chưa lưu gì: báo lỗi và Thử lại', (tester) async {
      phone(tester);
      final env = TestEnv();
      await pumpApp(tester, env);
      env.api.offline = true;
      await goTo(tester, '/them/anh-video');
      expect(find.text('Thử lại'), findsOneWidget);
    });
  });

  testWidgets('Giới thiệu: nguồn và giấy phép, mở trang giấy phép mã nguồn mở', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await goTo(tester, '/them/gioi-thieu');
    expect(find.text('Phiên bản $appVersion'), findsOneWidget);
    for (final s in [
      'Thời tiết: Open-Meteo (CC BY 4.0)',
      'Icon: Lucide (ISC)',
      'Phông chữ: Be Vietnam Pro (OFL)',
      'Bản đồ nền: Google Maps',
    ]) {
      expect(find.text(s), findsOneWidget);
    }
    expect(find.textContaining('Meteocons'), findsNothing);
    await tapText(tester, 'Giấy phép mã nguồn mở');
    expect(find.byType(LicensePage), findsOneWidget);
  });

  for (final path in [
    '/them',
    '/them/thon',
    '/them/tro-ly',
    '/them/gioi-thieu',
    '/them/anh-video',
    '/them/anh-video?tab=video',
    '/them/anh-video/dien-tap-ung-pho-sat-lo-khu-vuc-4',
    '/them/cai-dat-thong-bao',
  ]) {
    testWidgets('cỡ chữ 200%: $path không vỡ bố cục', (tester) async {
      phone(tester, scale: 2);
      final env = TestEnv();
      env.user.values[UserKey.hamlet] = naPai;
      await pumpApp(tester, env);
      await goTo(tester, path);
      await scrollThrough(tester, times: 8);
    });
  }

  testWidgets('cỡ chữ 200%: lần mở đầu hai bước và màn xin quyền không vỡ bố cục', (tester) async {
    phone(tester, scale: 2);
    final env = TestEnv(location: FakeLocation(position: nearKv2))
      ..firstRun = true
      ..realPermissionPage = true;
    await pumpApp(tester, env);
    await scrollThrough(tester, times: 6);
    await tester.drag(mainList(), const Offset(0, 5000)); // thanh bước nằm đầu danh sách
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bỏ qua'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await scrollThrough(tester, times: 4);
    await tester.tap(find.text('Bỏ qua'));
    await tester.pumpAndSettle();
    await goTo(tester, '/them/phan-anh');
    await tapText(tester, 'Dùng vị trí hiện tại');
    expect(find.text('Tìm khu sơ tán gần bạn'), findsOneWidget);
    await scrollThrough(tester, times: 4);
    await hideKeyboard(tester);
  });
}
