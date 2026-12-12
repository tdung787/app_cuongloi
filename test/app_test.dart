import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/theme/app_theme.dart';
import 'package:pcttcuongloi/core/widgets/app_button.dart';
import 'package:pcttcuongloi/core/widgets/app_header.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/features/emergency/emergency_sheet.dart';
import 'package:pcttcuongloi/features/shell/app_shell.dart';

import 'support/harness.dart';

/// App với dữ liệu ghi sẵn, bộ nhớ đệm trong RAM, không gọi mạng thật.
Widget _app() => TestEnv().app();

Widget _wrap(Widget child, {double scale = 1}) => MaterialApp(
  theme: buildAppTheme(),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
      child: Scaffold(body: child),
    ),
  ),
);

void main() {
  setUpAll(loadFonts);

  testWidgets('5 tab theo thứ tự, chuyển tab, thanh tiêu đề thu còn 48 ở Bản đồ', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final bar = find.byType(AppTabBar);
    for (final t in appTabs) {
      expect(find.descendant(of: bar, matching: find.text(t.label)), findsOneWidget);
    }
    expect(find.text('Thời tiết và cảnh báo'), findsOneWidget);
    expect(find.bySemanticsLabel('Tìm kiếm'), findsNothing);

    await tester.tap(find.descendant(of: bar, matching: find.text('Bản đồ')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Tìm kiếm'), findsOneWidget);
    expect(find.text('Thời tiết và cảnh báo'), findsNothing);
    expect(tester.getSize(find.byType(AppHeader)).height, 48 + 24); // cộng thanh trạng thái
  });

  testWidgets('Tab Tin có chấm đỏ khi dữ liệu có bản tin cấp 2 đang hiệu lực', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Tin, có cảnh báo mới'), findsOneWidget);
  });

  testWidgets('Nút trên thanh tiêu đề mở bảng "Gọi khẩn cấp" đủ 112-115', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Gọi khẩn cấp'));
    await tester.pumpAndSettle();
    for (final e in emergencyNumbers) {
      expect(find.bySemanticsLabel('Gọi ${e.number}, ${e.name}'), findsOneWidget);
    }
  });

  testWidgets('Chạm một dòng là gọi đúng số; không mở được thì báo', (tester) async {
    final dialed = <String>[];
    var ok = true;
    await tester.pumpWidget(
      _wrap(
        EmergencyList(
          dial: (n) async {
            dialed.add(n);
            return ok;
          },
        ),
      ),
    );

    await tester.tap(find.text('Công an'));
    await tester.pump();
    expect(dialed, ['113']);
    expect(find.byType(SnackBar), findsNothing);

    ok = false;
    await tester.tap(find.text('Cấp cứu y tế'));
    await tester.pump();
    expect(dialed, ['113', '115']);
    expect(find.text('Không mở được ứng dụng gọi điện. Hãy bấm số 115 trên máy.'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('cỡ chữ ${(scale * 100).round()}%: cột số của bảng Gọi khẩn cấp nở theo, số không xuống dòng', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const EmergencyList(), scale: scale));
      for (final e in emergencyNumbers) {
        final p = tester.renderObject<RenderParagraph>(find.text(e.number));
        expect(p.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width), reason: '${e.number} vừa cột');
      }
    });
  }

  group('Thanh tiêu đề theo cỡ chữ', () {
    for (final (scale, subtitle, label) in [(1.0, true, true), (1.3, false, false), (2.0, false, false)]) {
      testWidgets('cỡ ${(scale * 100).round()}%: không vỡ, dòng phụ $subtitle, nhãn nút $label', (tester) async {
        phone(tester);
        await tester.pumpWidget(_wrap(AppHeader(onEmergency: () {}), scale: scale));
        expect(tester.takeException(), isNull);
        expect(find.text('Thời tiết và cảnh báo'), subtitle ? findsOneWidget : findsNothing);
        expect(find.text('Gọi khẩn cấp'), label ? findsOneWidget : findsNothing);
        // Nút luôn còn và luôn có nhãn đọc.
        expect(find.bySemanticsLabel('Gọi khẩn cấp'), findsOneWidget);
      });
    }
  });

  testWidgets('Thanh tab không vỡ ở cỡ chữ 200%', (tester) async {
    phone(tester);
    final tabs = [for (final t in appTabs) (label: t.label, icon: t.icon)];
    await tester.pumpWidget(_wrap(AppTabBar(tabs: tabs, currentIndex: 0, onTap: (_) {}), scale: 2));
    expect(tester.takeException(), isNull);
  });

  group('Chiều cao thanh tab theo đệm dưới', () {
    // (đệm, cao cả thanh): 3 nút 64 + đệm; cử chỉ 64 nếu còn ≥ 52 nội dung, không thì 52 + đệm.
    for (final (inset, height) in [(48.0, 112.0), (0.0, 64.0), (12.0, 64.0), (24.0, 76.0), (34.0, 86.0)]) {
      testWidgets('đệm $inset → $height', (tester) async {
        phone(tester);
        tester.view.padding = tester.view.viewPadding = FakeViewPadding(bottom: inset * 3);
        final tabs = [for (final t in appTabs) (label: t.label, icon: t.icon)];
        await tester.pumpWidget(
          _wrap(
            Align(
              alignment: Alignment.bottomCenter,
              child: AppTabBar(tabs: tabs, currentIndex: 0, onTap: (_) {}),
            ),
          ),
        );
        expect(tester.getSize(find.byType(AppTabBar)).height, height);
      });
    }
  });

  testWidgets('Nút "Đang gửi…" giữ kích thước và không bấm được lần hai', (tester) async {
    var taps = 0;
    Widget button(bool loading) => _wrap(
      Center(
        child: AppButton(label: 'Gửi phản ánh', loading: loading, onPressed: () => taps++),
      ),
    );

    await tester.pumpWidget(button(false));
    final size = tester.getSize(find.byType(AppButton));
    await tester.tap(find.byType(AppButton));
    expect(taps, 1);

    await tester.pumpWidget(button(true));
    expect(tester.getSize(find.byType(AppButton)), size);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(AppButton));
    expect(taps, 1);
  });
}
