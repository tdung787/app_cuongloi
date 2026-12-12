// Ảnh trước và sau của lỗi 2 và lỗi 3 trên bản thật (không có DU_LIEU_GIA): gọi máy chủ thật của xã, CHỈ ĐỌC.
// Không gửi phản ánh, không hỏi trợ lý, không đánh giá câu trả lời.
//   adb shell pm clear vn.edu.girc.pcttcuongloi
//   flutter test integration_test/review_sua_loi_that_test.dart -d emulator-5554 --dart-define=ANH=truoc|sau
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';

import 'support/review_kit.dart';

const _anh = String.fromEnvironment('ANH', defaultValue: 'sau');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('bản thật: lần mở đầu và chip Cảnh báo, chỉ đọc', timeout: const Timeout(Duration(minutes: 15)), (
    tester,
  ) async {
    final host = await Host.connect();
    final r = Review(tester, host, prefix: '${_anh}_that_');
    await r.cmd('font 1.0');
    await r.cmd('net on');
    await r.launch();

    await r.step('3_lan_dau', () async {
      if (!await r.waitFor(find.text('Chọn thôn của bạn'), ms: 8000)) throw StateError('không mở màn chọn thôn');
      // Danh sách thôn lấy từ /api/danh-muc thật: chọn thôn đầu tiên.
      await r.waitFor(find.textContaining('Xóm'), ms: 10000);
      await r.tap(find.textContaining('Xóm').hitTestable());
      await r.tapText('Tiếp tục', wait: 5000);
      if (Review.found(find.text('Để sau'))) await r.tapText('Để sau', wait: 3000);
      if (!await r.waitFor(find.byType(AppTabBar), ms: 10000)) throw StateError('chưa vào Trang chủ');
      await r.settle(8000);
      await r.shot('3_trang_chu_ngay_sau_lan_dau');
    });
    await r.step('2_tin', () async {
      await r.tab('Tin');
      await r.settle(6000);
      await r.shot('2_tin_hang_chip');
      await r.tap(find.widgetWithText(AppChip, 'Cảnh báo'), wait: 5000);
      await r.shot('2_chip_canh_bao');
    });

    for (final e in r.appErrors) {
      debugPrint('REVIEW KQ LỖI APP $e');
      await host.send('log LỖI APP $e');
    }
    r.restoreErrorHandler();
    await host.close();
  });
}
