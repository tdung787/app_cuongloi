// Bản thật (không có DU_LIEU_GIA), CHỈ ĐỌC: thôn ở Khu vực 4 có được ghép với bản tin của Khu vực 4 không.
// Máy chủ trả khu_vuc kèm toạ độ ("Khu vực 4 (22.296, 106.146)"). Không gửi phản ánh, không hỏi trợ lý.
//   python3 tool/review/shot_server.py review/khu-vuc &
//   adb reverse tcp:8765 tcp:8765
//   adb shell pm clear vn.edu.girc.pcttcuongloi
//   flutter test integration_test/review_khu_vuc_that_test.dart -d emulator-5554 --dart-define=ANH=truoc|sau
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/features/warnings/presentation/warning_card.dart';

import 'support/review_kit.dart';

const _anh = String.fromEnvironment('ANH', defaultValue: 'sau');

/// Thôn có tâm gần điểm đo Khu vực 4 nhất. Lần chạy "trước" (15:00 ngày 12/12/2026) máy chủ còn thôn mẫu
/// "[MẪU] Xóm Mẫu Bản Chang"; từ 15:18 là tên thôn thật. Đổi bằng --dart-define=THON=...
const _hamlet = String.fromEnvironment('THON', defaultValue: 'Bản Cằm');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('bản thật: ghép khu vực của bản tin với thôn, chỉ đọc', timeout: const Timeout(Duration(minutes: 15)), (
    tester,
  ) async {
    final host = await Host.connect();
    final r = Review(tester, host, prefix: '${_anh}_that_');
    await r.cmd('font 1.0');
    await r.cmd('net on');
    await r.launch();

    await r.step('lan_dau_khu_vuc_4', () async {
      if (!await r.waitFor(find.text('Chọn thôn của bạn'), ms: 8000)) throw StateError('không mở màn chọn thôn');
      await r.waitFor(find.textContaining('Xóm'), ms: 10000);
      await r.tap(find.text(_hamlet).hitTestable());
      await r.tapText('Tiếp tục', wait: 5000);
      if (Review.found(find.text('Để sau'))) await r.tapText('Để sau', wait: 3000);
      if (!await r.waitFor(find.byType(AppTabBar), ms: 10000)) throw StateError('chưa vào Trang chủ');
      await r.settle(8000);
      await r.shot('kv_trang_chu');
    });
    await r.step('ban_tin_khu_vuc_4', () async {
      await r.tab('Tin');
      await r.settle(5000);
      await r.tap(find.widgetWithText(AppChip, 'Cảnh báo'), wait: 4000);
      await r.shot('kv_chip_canh_bao');
      // Bản tin đang hiệu lực đầu tiên (máy chủ xếp bản đang hiệu lực lên đầu).
      await r.tap(find.byType(WarningCard).first, wait: 4000);
      await r.settle(2000);
      await r.shot('kv_chi_tiet_ban_tin');
      final mine = Review.found(find.textContaining('khu vực của bạn'));
      await host.send('log GHÉP KHU VỰC: ${mine ? 'CÓ' : 'KHÔNG'} chip "khu vực của bạn"');
    });

    for (final e in r.appErrors) {
      debugPrint('REVIEW KQ LỖI APP $e');
      await host.send('log LỖI APP $e');
    }
    r.restoreErrorHandler();
    await host.close();
  });
}
