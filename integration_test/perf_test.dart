// Đo thời gian khung hình trên máy ảo (bản --profile), xem test_driver/perf_driver.dart.
// Số đo trên máy ảo chỉ để tham khảo, không thay cho máy thật.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';

import 'support/review_kit.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('độ mượt: cuộn Trang chủ, cuộn Tin, phát bản đồ 4x', (tester) async {
    final r = Review(tester, null, prefix: '');
    await r.launch();
    // Máy mới cài: qua nhanh lần mở đầu.
    if (find.text('Chọn thôn của bạn').evaluate().isNotEmpty) {
      await r.tap(find.textContaining('Bản Cằm'));
      await r.tapText('Tiếp tục');
      if (find.text('Để sau').evaluate().isNotEmpty) await r.tapText('Để sau');
      if (find.text('Bỏ qua').evaluate().isNotEmpty) await r.tapText('Bỏ qua');
    }
    await r.go('/');
    await r.settle(6000);

    final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    Future<void> scrollBackAndForth() async {
      for (var i = 0; i < 3; i++) {
        await tester.fling(list.hitTestable().last, const Offset(0, -1200), 2500);
        await r.settle(1500);
        await tester.fling(list.hitTestable().last, const Offset(0, -1200), 2500);
        await r.settle(1500);
        await tester.fling(list.hitTestable().last, const Offset(0, 2400), 2500);
        await r.settle(1500);
      }
    }

    await binding.traceAction(scrollBackAndForth, reportKey: 'cuon_trang_chu');

    await r.go('/tin-tuc');
    await r.settle(4000);
    await binding.traceAction(scrollBackAndForth, reportKey: 'cuon_tin');

    await r.go('/ban-do');
    await r.settle(6000);
    await r.tap(find.widgetWithText(AppChip, 'Sạt lở').hitTestable(), wait: 4000);
    await r.tapLabel('Mở rộng thanh thời gian');
    // Tốc độ 1x → 2x → 4x.
    await r.tapLabel(RegExp('^Tốc độ'));
    await r.tapLabel(RegExp('^Tốc độ'));
    await binding.traceAction(() async {
      await r.tapLabel('Phát', wait: 0);
      await r.settle(12000);
    }, reportKey: 'phat_ban_do_4x');
    for (final e in r.appErrors) {
      debugPrint('PERF LỖI APP $e');
    }
    r.restoreErrorHandler();
  });
}
