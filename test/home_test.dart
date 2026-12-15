import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/widgets/app_header.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/core/widgets/demo_banner.dart';
import 'package:pcttcuongloi/features/home/domain/home_data.dart';
import 'package:pcttcuongloi/features/home/presentation/mini_map.dart';
import 'package:pcttcuongloi/core/theme/tokens.dart';
import 'package:pcttcuongloi/core/utils/format.dart';
import 'package:pcttcuongloi/features/map/domain/risk.dart';
import 'package:pcttcuongloi/features/map/domain/shelters.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('Có bản tin hiệu lực: dải cảnh báo cấp cao nhất và "+1 bản tin khác"', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv());
    // Bản tin chung (rét hại) lấy tiêu đề làm tên; thứ tự của máy chủ, không sắp xếp lại.
    expect(find.text('Cảnh báo rét hại trên địa bàn xã Cường Lợi'), findsOneWidget);
    expect(find.text('Cấp 2 - Nguy cơ cao · Toàn xã · phát 11:30'), findsOneWidget);
    expect(find.text('+1 bản tin khác'), findsOneWidget); // bản chưa tới giờ hiệu lực không tính
    expect(find.text('Tình hình hôm nay'), findsOneWidget);
    expect(find.text('Cập nhật 14:00'), findsOneWidget); // danh_gia_luc, nằm dòng dưới tiêu đề
    // Câu tình hình app tự ghép, cấp đứng trước; các ô theo tinh_hinh.
    expect(find.text('Theo dõi: sạt lở'), findsOneWidget);
    expect(find.text('Mưa lớn nhất 24 giờ (đã qua và dự báo)'), findsOneWidget);
    expect(find.text('0,4 mm · Thôn Bản Pìn'), findsOneWidget);
    expect(find.text('Điểm nguy cơ ở khu vực đang có cảnh báo'), findsOneWidget);
    expect(find.text('12 điểm · 2 thôn'), findsOneWidget);
  });

  testWidgets('Dải cảnh báo: tiêu đề tối đa 2 dòng cắt bằng "…", khu vực luôn đủ ở dòng cấp; có ten_ngan thì dùng', (
    tester,
  ) async {
    phone(tester);
    final home = await RecordedApi().get('/api/trang-chu') as Map<String, Object?>;
    final first = (home['canh_bao']! as List).first! as Map<String, Object?>;
    Future<void> pumpWith(Map<String, Object?> w) async {
      final env = TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/trang-chu': {
              ...home,
              'canh_bao': [w],
            },
          },
        ),
      );
      await pumpApp(tester, env);
    }

    final long =
        'Cảnh báo rét hại, rét đậm kéo dài trên địa bàn toàn xã Cường Lợi và các xã lân cận từ đêm nay tới hết tuần';
    await pumpWith({...first, 'tieu_de': long});
    final title = tester.widget<Text>(find.textContaining('Cảnh báo rét hại, rét đậm'));
    expect(title.maxLines, 2);
    expect(title.overflow, TextOverflow.ellipsis);
    final painter = TextPainter(
      text: TextSpan(text: title.data, style: title.style),
      maxLines: 2,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: tester.getSize(find.byWidget(title)).width);
    expect(painter.didExceedMaxLines, isTrue, reason: 'tiêu đề này dài hơn 2 dòng nên bị cắt');
    // Khu vực nằm ở dòng cấp, không bị cắt theo tiêu đề.
    expect(find.text('Cấp 2 - Nguy cơ cao · Toàn xã · phát 11:30'), findsOneWidget);

    await pumpWith({...first, 'tieu_de': long, 'ten_ngan': 'Rét hại'});
    expect(find.text('Rét hại'), findsOneWidget);
    expect(find.bySemanticsLabel('Xem bản tin Rét hại'), findsOneWidget);
  });

  test('Câu tình hình: cấp đứng trước, các loại cùng cấp cao nhất', () {
    String? headline(Object? sl, Object? ng) => TodaySituation.fromJson({
      'cap': {'sat_lo': sl, 'ngap': ng},
    }, updatedAt: DateTime(2026)).headline;
    expect(headline(0, 0), 'Bình thường, chưa có nguy cơ sạt lở, ngập');
    expect(headline(2, 2), 'Nguy cơ cao: sạt lở, ngập');
    expect(headline(1, 3), 'Rất cao: ngập');
    expect(headline(2, 1), 'Nguy cơ cao: sạt lở');
  });

  testWidgets('Bản thử nghiệm: dải "Bản thử - dữ liệu giả" trên đầu mọi màn, thanh tiêu đề nằm ngay dưới', (
    tester,
  ) async {
    phone(tester);
    await pumpApp(tester, TestEnv()..demo = true);
    for (final tab in ['Trang chủ', 'Bản đồ', 'Tin']) {
      await openTab(tester, tab);
      expect(find.text(demoBannerText), findsOneWidget, reason: tab);
      final banner = tester.getRect(
        find.ancestor(of: find.text(demoBannerText), matching: find.byType(Material)).first,
      );
      final header = tester.getRect(find.byType(AppHeader));
      expect(banner.top, tester.view.viewPadding.top / tester.view.devicePixelRatio, reason: tab);
      expect(header.top, banner.bottom, reason: tab); // không chừa lề thanh trạng thái lần nữa
    }
  });

  testWidgets('Bản thường: không có dải bản thử', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv());
    expect(find.text(demoBannerText), findsNothing);
  });

  testWidgets('Không có bản tin: không có dải cảnh báo', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv(api: RecordedApi(overrides: {'/api/trang-chu': calmHome()})));
    expect(find.textContaining('bản tin khác'), findsNothing);
    expect(find.text('Cấp 0 - Bình thường'), findsOneWidget);
    expect(find.text('Bình thường, chưa có nguy cơ sạt lở, ngập'), findsOneWidget);
    // `risk` null (không khu vực nào có cấp): ẩn ô điểm nguy cơ.
    expect(find.text('Điểm nguy cơ ở khu vực đang có cảnh báo'), findsNothing);
    expect(find.text('Gió giật mạnh nhất 24 giờ tới'), findsOneWidget);
  });

  testWidgets('Mất mạng có dữ liệu cũ: dải "Không có mạng" kèm giờ của dữ liệu', (tester) async {
    phone(tester);
    final env = TestEnv()..now = DateTime(2026, 12, 10, 13, 7);
    await pumpApp(tester, env);
    env
      ..api.offline = true
      ..now = testNow;
    await pumpApp(tester, env, key: UniqueKey()); // mở lại app
    expect(find.text('Không có mạng. Đang xem dữ liệu lúc 13:07, 10/12.'), findsOneWidget);
    expect(find.text('Cảnh báo rét hại trên địa bàn xã Cường Lợi'), findsOneWidget);
  });

  testWidgets('Khu sơ tán gần nhất: chưa có quyền thì có nút, bấm thì xin quyền rồi hiện khu gần nhất', (tester) async {
    phone(tester);
    final env = TestEnv(location: FakeLocation(position: nearKv2));
    await pumpApp(tester, env);
    final button = find.text('Dùng vị trí của tôi');
    await scrollTo(tester, button);
    expect(env.location.requests, 0); // không tự bật hộp thoại xin quyền
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(env.location.requests, 1);
    expect(find.textContaining('theo vị trí máy'), findsOneWidget);
    expect(find.text('Chỉ đường'), findsOneWidget);
  });

  test('Bản đồ thu nhỏ: khung nhìn bao vị trí và khu sơ tán, bán kính tối thiểu 1,5 km', () {
    const radius = 1500.0;
    double km(double deg) => deg * 111.32;
    final near = focusBounds(nearKv2, (lat: nearKv2.lat + 0.001, lon: nearKv2.lon), minRadiusM: radius);
    expect(km(near.north - near.south) / 2, closeTo(1.5, 0.01));
    const far = (lat: 22.36, lon: 106.19); // khoảng 5,6 km
    final b = focusBounds(nearKv2, far, minRadiusM: radius);
    for (final p in [nearKv2, far]) {
      expect(p.lat, inExclusiveRange(b.south, b.north));
      expect(p.lon, inExclusiveRange(b.west, b.east));
    }
    expect(km(b.north - b.south) / 2, greaterThan(1.5));
  });

  test('Mức nguy cơ của điểm: mã máy chủ ra nhãn có màu trong token, không có xanh lá', () {
    expect([riskLabel('trung_binh'), riskLabel('cao'), riskLabel(null)], ['Trung bình', 'Cao', 'Chưa đánh giá']);
    for (final code in ['thap', 'trung_binh', 'cao', 'rat_cao', null, 'la']) {
      expect(Pending.pointRisk[riskLabel(code)], isNotNull);
    }
  });

  test('Điểm nguy cơ: mã lạ hiện "Chưa đánh giá" và báo kèm mã và id điểm', () {
    final logged = <String>[];
    Map<String, Object?> point(Object id, Object? code) => {
      'geometry': {
        'type': 'Point',
        'coordinates': [106.1, 22.3],
      },
      'properties': {'id': id, 'muc_do_nguy_co': code},
    };
    final points = parseRiskPoints(
      {
        'features': [point(1, 'cao'), point(2, null), point(77, 'cuc_cao')],
      },
      layer: 'diem-sat-lo',
      onUnknown: logged.add,
    );
    expect(points.map((p) => p.level), ['Cao', 'Chưa đánh giá', 'Chưa đánh giá']);
    expect(logged, ['Mã mức nguy cơ lạ "cuc_cao" ở điểm id=77 (lớp diem-sat-lo)']);
    expect(points.map((p) => p.layer).toSet(), {'diem-sat-lo'});
  });

  test('Khu sơ tán gần nhất theo khoảng cách', () {
    final shelters = Shelter.fromGeojson({
      'features': [
        {
          'geometry': {
            'type': 'Point',
            'coordinates': [106.20, 22.30],
          },
          'properties': {'ten': 'Xa', 'stt': 1},
        },
        {
          'geometry': {
            'type': 'Point',
            'coordinates': [106.146, 22.332],
          },
          'properties': {'ten': null, 'stt': 165},
        },
      ],
    });
    final n = nearestShelter(shelters, nearKv2)!;
    expect(n.shelter.name, 'Khu sơ tán số 165'); // chưa có tên thì dùng số hiệu
    expect(n.meters, lessThan(100));
    expect(fmtDistance(1234), '1,2 km');
    expect(fmtDistance(347), '350 m');
  });

  testWidgets('Chạm bản đồ thu nhỏ thì mở tab Bản đồ', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv());
    await scrollTo(tester, find.byType(MiniMap));
    await tester.tap(find.byType(MiniMap));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AppHeader)).height, 48 + 24); // thanh tiêu đề thu gọn của Bản đồ
  });

  testWidgets('Nhãn thanh tab luôn hiện đủ chữ, tự thu nhỏ vừa ô ở mọi cỡ chữ', (tester) async {
    for (final scale in [1.0, 1.3, 2.0]) {
      phone(tester, scale: scale);
      await pumpApp(tester, TestEnv(), key: ValueKey(scale));
      for (final label in ['Trang chủ', 'Bản đồ', 'Thời tiết', 'Tin', 'Thêm']) {
        final text = find.descendant(of: find.byType(AppTabBar), matching: find.text(label));
        final paragraph = tester.renderObject<RenderParagraph>(text);
        expect(paragraph.didExceedMaxLines, isFalse, reason: '$label ở $scale');
        expect(tester.getRect(text).width, lessThanOrEqualTo(360 / 5), reason: '$label ở $scale');
      }
    }
  });

  testWidgets('Cỡ chữ 200%: Trang chủ không vỡ bố cục', (tester) async {
    phone(tester, scale: 2);
    await pumpApp(
      tester,
      TestEnv(
        location: FakeLocation(state: LocationAccess.granted, position: nearKv2),
      ),
    );
    await scrollThrough(tester);
  });
}
