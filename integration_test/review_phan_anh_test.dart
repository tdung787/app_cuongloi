// Chạy bổ sung phần phản ánh của review_demo_test.dart (cùng bước, cùng tên ảnh). Chạy như review_demo_test:
//   python3 tool/review/shot_server.py review/<commit>/may_ao &
//   adb reverse tcp:8765 tcp:8765
//   flutter test integration_test/review_demo_test.dart -d emulator-5554 --dart-define=DU_LIEU_GIA=true
// Mỗi bước chụp cả màn hình máy ảo (qua adb), lỗi ở một bước không dừng các bước sau.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/widgets/app_button.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/core/widgets/app_text_field.dart';
import 'package:pcttcuongloi/features/permissions/permission_page.dart' show rootNavigatorKey;

import 'support/review_kit.dart';

const _pkg = 'vn.edu.girc.pcttcuongloi.demo';

/// Ngoài xã (TP Thái Nguyên), giữa xóm mẫu Nà Pài, cách điểm sạt lở #121 (Cao) 150 m về phía bắc.
const _naPai = '106.1799 22.32017';

Finder field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppTextField && w.label == label),
  matching: find.byType(TextField),
);

Finder chip(String label) => find.widgetWithText(AppChip, label);

/// Nút gửi ở cuối form (không nhầm với tiêu đề trang "Gửi phản ánh").
final sendButton = find.widgetWithText(AppButton, 'Gửi phản ánh');

/// Nút nổi trên bản đồ, tìm theo icon.
Finder fab(IconData icon) => find.byIcon(icon);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('kiểm thử bổ sung: phản ánh', timeout: const Timeout(Duration(minutes: 20)), (tester) async {
    final host = await Host.connect();
    final r = Review(tester, host, prefix: '');
    await r.cmd('font 1.0');
    await r.cmd('net on');
    await r.launch();
    await r.step('08_lan_dau_chon_tay', () async {
      if (!await r.waitFor(find.text('Chọn thôn của bạn'), ms: 8000)) return;
      await r.tapText('[MẪU] Xóm Mẫu Nà Pài');
      await r.tapText('Tiếp tục', wait: 3000);
      if (Review.found(find.text('Cho phép'))) {
        await r.tapText('Cho phép', wait: 2500);
        await r.cmd('allow_location');
        await r.settle(3000);
      }
      if (!await r.waitFor(find.byType(AppTabBar), ms: 10000)) throw StateError('chưa vào Trang chủ');
    });
    await r.cmd('geo $_naPai $_pkg');
    await r.go('/them/phan-anh');
    await r.step('05_chon_anh_lai', () async {
      await r.scrollTo(find.text('Thư viện'));
      await r.tapText('Thư viện', wait: 3000);
      await r.cmd('pick_photo');
      await r.settle(5000);
      await r.shot('05_da_chon_anh_lan_2');
    });
    // ---------- 5, 10, 12. Phản ánh ----------
    await r.step('05_gui_thanh_cong', () async {
      await r.tapText('Dùng vị trí hiện tại', wait: 6000);
      await r.shot('05_da_lay_vi_tri');
      await r.scrollTo(chip('Cây đổ điện đứt'));
      for (var i = 0; i < 3 && !tester.widget<AppChip>(chip('Cây đổ điện đứt')).selected; i++) {
        await r.tap(chip('Cây đổ điện đứt'));
      }
      await r.enter(field('Mô tả sự việc'), 'Cây keo đổ chắn ngang đường liên xóm, gần cầu tràn.');
      await r.hideKeyboard();
      await r.scrollTo(sendButton);
      await r.shot('dbg_05_truoc_khi_bam');
      await r.tap(sendButton, wait: 1000);
      await r.shot('dbg_05_sau_1s');
      await r.settle(5000);
      await r.shot('dbg_05_sau_6s');
      if (!await r.waitFor(find.text('Đã gửi phản ánh'), ms: 30000)) {
        await r.shot('loi_05_gui_con_o_form');
        final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data).whereType<String>();
        await host.send('log CHỮ TRÊN FORM: ${texts.join(' | ')}');
        throw StateError('chưa sang màn đã gửi');
      }
      await r.shot('05_gui_thanh_cong');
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

/// Đóng bảng trượt, hộp thoại đang mở (như bấm Back trong app).
void rootPop() => rootNavigatorKey.currentState?.maybePop();
