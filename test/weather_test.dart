import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/utils/format.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/features/weather/domain/weather.dart';
import 'package:pcttcuongloi/features/weather/domain/weather_text.dart';
import 'package:pcttcuongloi/features/weather/presentation/rain_temp_chart.dart';
import 'package:pcttcuongloi/features/weather/presentation/weather_widgets.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

WeatherReport sample() =>
    WeatherReport.fromJson(jsonDecode(File('test/data/thoi_tiet.json').readAsStringSync()) as Json);

Future<void> openWeather(WidgetTester tester) async {
  await tester.tap(find.descendant(of: find.byType(AppTabBar), matching: find.text('Thời tiết')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  group('Dữ liệu thời tiết (mẫu ghi từ máy chủ)', () {
    final w = sample();

    test('"bây giờ" theo giờ máy chủ: 24 giờ đã qua đứng trước', () {
      expect(w.nowIndex, 24);
      expect(w.nextHours(5).first.time, w.current.time);
      expect(w.past24h.length, 24);
      expect(w.past24h.last.time, w.current.time);
      expect(w.rainPast24h, closeTo(w.hours.sublist(1, 25).fold<double>(0, (s, h) => s + h.rain!), 1e-9));
      expect(w.next24hEnd.difference(w.current.time), const Duration(hours: 25));
    });

    test('mưa 24 giờ tới tự cộng từ từng giờ, đọc được phản hồi không còn mua_24h_toi (máy chủ từ 15/12/2026)', () {
      final j = jsonDecode(File('test/data/thoi_tiet.json').readAsStringSync()) as Json;
      expect(w.rainNext24h, closeTo(j.remove('mua_24h_toi')! as double, 0.05));
      j.addAll({
        'mua_hom_qua': 4.3,
        'mua_hom_nay': 26.9,
        'mua_hom_nay_da_do': 3.2,
        'mua_ngay_mai': 17.7,
        'nhac_mua': {'mm': 16, 'label': 'Mưa vừa', 'tone': 'sky', 'ngay': 'hôm nay'},
      });
      final now = WeatherReport.fromJson(j);
      expect(now.rainNext24h, w.rainNext24h);
      expect(now.reminder, isNull);
    });

    test('ô chọn điểm: Toàn xã và 9 thôn của máy chủ', () {
      expect(weatherChoices(w).map((c) => c.name), [
        'Toàn xã',
        ...[
          'Thôn Hoa Lư',
          'Thôn Vũ Loan',
          'Thôn Bản Pìn',
          'Thôn Bản Cằm',
          'Thôn Nà Tâng',
          'Thôn Văn Học',
          'Thôn Nà Chè',
          'Thôn Thống Nhất',
          'Thôn Nà Nưa',
        ],
      ]);
      expect(weatherChoices(w).first.id, isNull);
    });

    test('rét: dưới 13° tô tím; nhiệt độ trung bình ngày quyết định rét đậm, rét hại', () {
      // So trên số đã làm tròn như đang hiện: 12,6° hiện "13°" thì không tô tím.
      expect(isCold(12.4), isTrue);
      expect(isCold(12.6), isFalse);
      expect(isCold(13), isFalse);
      Json day(double min, double max) => {
        'ngay': '2026-12-11',
        'thap_nhat': min,
        'cao_nhat': max,
        'tong_mua': 0,
        'ma_thoi_tiet': 3,
      };
      expect(WeatherDay.fromJson(day(5, 10)).cold, 'rét hại');
      expect(WeatherDay.fromJson(day(12, 17)).cold, 'rét đậm');
      expect(WeatherDay.fromJson(day(16, 24)).cold, isNull);
    });

    test('lời nhắc: mẫu hiện tại không có; rét dưới 13° và mưa từ 5 mm/giờ trong 24 giờ tới thì nhắc', () {
      expect(reminders(w), isEmpty);
      final j = jsonDecode(File('test/data/thoi_tiet.json').readAsStringSync()) as Json;
      final hours = (j['gio']! as List).cast<Json>();
      hours[30]['nhiet_do'] = 5.4;
      hours[40]['luong_mua'] = 6.0;
      hours[60]['nhiet_do'] = 2.0; // quá 24 giờ tới: không tính
      expect(reminders(WeatherReport.fromJson(j)), [
        'Sắp có mưa to trên 5 mm/giờ. Không đi qua ngầm, tràn và tránh xa taluy.',
        'Trời rét, đêm nay xuống 5°. Giữ ấm khi ra ngoài, không đốt than sưởi trong phòng kín.',
      ]);
      j['nhac_mua'] = 'Mưa lớn đang tới gần.';
      expect(
        reminders(WeatherReport.fromJson(j)).first,
        'Mưa lớn đang tới gần.',
      ); // máy chủ đã nhắc mưa thì không nhắc thêm
    });

    test('"Ngày mai": "đến 18°" đi liền, không ngắt dòng giữa', () {
      expect(tomorrowText(w), 'Ngày mai: 14° đến\u00A018°');
    });

    test('hướng gió: thổi từ Đông Bắc về Tây Nam', () {
      expect(windText(45), 'Đông Bắc, thổi về Tây Nam');
      expect(windText(350), 'Bắc, thổi về Nam');
    });

    test('số kiểu Việt Nam', () {
      expect(
        [fmtNum(0.4), fmtNum(2.0), fmtNum(0), fmtNum(12.25), fmtNum(7.8, digits: 0)],
        ['0,4', '2', '0', '12,3', '8'],
      );
      expect(fmtTemp(15.4), '15°');
      expect(weekdayShort(DateTime(2026, 12, 13)), 'CN');
      expect(weekdayShort(DateTime(2026, 12, 9)), 'T4');
    });
  });

  testWidgets('Màn Thời tiết: đủ các mục, chọn khu vực thì lưu trên máy và tải đúng điểm', (tester) async {
    phone(tester);
    final env = TestEnv();
    await pumpApp(tester, env);
    await openWeather(tester);

    expect(find.text('Bây giờ · Toàn xã'), findsOneWidget);
    for (final t in ['Mưa 24 giờ tới', 'Mưa 24 giờ qua', 'Độ ẩm', 'Gió']) {
      expect(find.text(t), findsOneWidget);
    }
    for (final t in ['Mưa và nhiệt độ', 'Các ngày tới', 'So sánh các điểm']) {
      await scrollTo(tester, find.text(t));
    }

    await tester.fling(mainList(), const Offset(0, 5000), 5000);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thôn Vũ Loan').hitTestable().first);
    await tester.pumpAndSettle();
    expect((env.user.values[UserKey.settings]! as Map)['diem_thoi_tiet'], 16);
    expect(env.api.calls, contains('/api/thoi-tiet?diem=16'));
    expect(find.text('Bây giờ · Thôn Vũ Loan'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('Các ngày tới: số và "mm" luôn liền một dòng, cỡ chữ $scale', (tester) async {
      phone(tester, scale: scale);
      await pumpApp(tester, TestEnv(api: RecordedApi(overrides: {'/api/thoi-tiet': wetWeather()})));
      await openWeather(tester);
      await scrollTo(tester, find.byType(DailyList));
      for (final mm in ['26,9 mm', '17,7 mm', '124,6 mm']) {
        final text = find.descendant(of: find.byType(DailyList), matching: find.text(mm)).first;
        final p = tester.renderObject<RenderParagraph>(
          find.descendant(of: text, matching: find.byType(RichText)).first,
        );
        final boxes = p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: mm.length));
        expect(boxes.map((b) => b.top).toSet(), hasLength(1), reason: mm);
        // Bề rộng thật trên màn không vượt ô: FittedBox co chữ chứ không cắt.
        final box = find.ancestor(of: text, matching: find.byType(FittedBox)).first;
        expect(tester.getRect(text).width, lessThanOrEqualTo(tester.getRect(box).width + 0.5), reason: mm);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Biểu đồ: mới mở thì chọn giờ hiện tại; chạm vào thì hiện số liệu giờ đó', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv());
    await openWeather(tester);
    await scrollTo(tester, find.byType(RainTempChart));
    final now = sample().current;
    expect(find.text('${hhmm(now.time)} · ${fmtMm(now.rain!)} · ${fmtTemp(now.temp!)}'), findsOneWidget);
    final plot = tester.getRect(
      find.descendant(of: find.byType(RainTempChart), matching: find.byType(CustomPaint)).last,
    );
    await tester.tapAt(Offset(plot.right - 1, plot.center.dy)); // sát mép phải: giờ cuối
    await tester.pump();
    final last = sample().nextHours(24).last;
    expect(find.text('${hhmm(last.time)} · ${fmtMm(last.rain!)} · ${fmtTemp(last.temp!)}'), findsOneWidget);
    await tester.tapAt(Offset(plot.left + 1, plot.center.dy)); // sát mép trái: lại giờ hiện tại
    await tester.pump();
    expect(find.text('${hhmm(now.time)} · ${fmtMm(now.rain!)} · ${fmtTemp(now.temp!)}'), findsOneWidget);
  });

  testWidgets('Mất mạng, chưa có dữ liệu: báo lỗi và nút Thử lại', (tester) async {
    phone(tester);
    await pumpApp(tester, TestEnv()..api.offline = true);
    await openWeather(tester);
    expect(find.text('Thử lại'), findsWidgets);
  });

  testWidgets('Cỡ chữ 200%: màn Thời tiết không vỡ bố cục', (tester) async {
    phone(tester, scale: 2);
    await pumpApp(tester, TestEnv());
    await openWeather(tester);
    await scrollThrough(tester, times: 12);
  });
}
