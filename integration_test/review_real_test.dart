// Đợt kiểm thử trên máy ảo, bản thật (không có DU_LIEU_GIA): gọi máy chủ thật của xã.
// Chỉ xem: Trang chủ, Thời tiết, Tin, Bản đồ và hỏi trợ lý đúng 1 câu.
// KHÔNG gửi phản ánh, KHÔNG đánh giá câu trả lời: sẽ tạo dữ liệu thật trên máy chủ.
//   flutter test integration_test/review_real_test.dart -d emulator-5554
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';

import 'support/review_kit.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('kiểm thử bản thật: chỉ xem', timeout: const Timeout(Duration(minutes: 20)), (tester) async {
    final host = await Host.connect();
    final r = Review(tester, host, prefix: 'that_');
    await r.cmd('font 1.0');
    await r.cmd('net on');
    await r.launch();

    await r.step('08_lan_dau', () async {
      if (!await r.waitFor(find.text('Chọn thôn của bạn'), ms: 8000)) return;
      // Danh sách thôn lấy từ /api/danh-muc thật: chọn thôn đầu tiên.
      await r.waitFor(find.textContaining('Xóm'), ms: 10000);
      await r.shot('08_lan_dau_chon_thon');
      final first = find.textContaining('Xóm').hitTestable();
      await r.tap(first);
      await r.tapText('Tiếp tục', wait: 3000);
      if (Review.found(find.text('Để sau'))) await r.tapText('Để sau', wait: 3000);
      if (!await r.waitFor(find.byType(AppTabBar), ms: 10000)) throw StateError('chưa vào Trang chủ');
    });
    await r.step('01_trang_chu', () async {
      await r.go('/');
      await r.settle(8000);
      await r.shot('01_trang_chu');
      await r.drag(-600);
      await r.shot('01_trang_chu_giua');
      await r.drag(-900);
      await r.shot('01_trang_chu_cuoi');
    });
    await r.step('03_thoi_tiet', () async {
      await r.tab('Thời tiết');
      await r.settle(6000);
      await r.shot('03_thoi_tiet');
      await r.drag(-700);
      await r.shot('03_thoi_tiet_bieu_do');
      await r.drag(-900);
      await r.shot('03_thoi_tiet_cuoi');
    });
    await r.step('04_tin', () async {
      await r.tab('Tin');
      await r.settle(6000);
      await r.shot('04_tin');
      await r.tap(find.widgetWithText(AppChip, 'Cảnh báo'), wait: 4000);
      await r.shot('04_tin_canh_bao');
      await r.tap(find.widgetWithText(AppChip, 'Tất cả'), wait: 4000);
      // Mở bài đầu tiên trong danh sách.
      await r.drag(-300);
      await r.tap(find.textContaining(RegExp(r'^\d{2}:\d{2}, \d{2}/\d{2}')).hitTestable(), wait: 5000);
      await r.shot('04_bai_viet');
    });
    await r.step('02_ban_do', () async {
      await r.tab('Bản đồ');
      await r.settle(8000);
      await r.shot('02_ban_do');
      await r.tap(find.widgetWithText(AppChip, 'Sạt lở'), wait: 6000);
      await r.shot('02_ban_do_sat_lo');
      await r.tapLabel('Lớp bản đồ');
      await r.shot('02_ban_do_bang_lop');
    });
    await r.step('06_tro_ly_1_cau', () async {
      await r.go('/them/tro-ly');
      await r.settle(2000);
      await r.enter(find.byType(TextField).hitTestable(), 'Thấy dấu hiệu sạt lở đất thì cần làm gì?');
      await r.tapLabel('Gửi câu hỏi', wait: 2000);
      // Trợ lý thật có thể trả lời chậm (tới 90 giây).
      await r.waitFor(find.text('Hữu ích'), ms: 95000);
      await r.hideKeyboard();
      await r.shot('06_tro_ly');
    });

    for (final line in r.results) {
      debugPrint('REVIEW KQ $line');
    }
    for (final e in r.appErrors) {
      debugPrint('REVIEW KQ LỖI APP $e');
      await host.send('log LỖI APP $e');
    }
    r.restoreErrorHandler();
    await host.close();
  });
}
