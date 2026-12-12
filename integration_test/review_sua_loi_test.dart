// Ảnh trước và sau của 7 chỗ sửa sau đợt kiểm thử 88e49bb (bản thử nghiệm). Chạy cùng kịch bản trên mã cũ và mã mới:
//   python3 tool/review/shot_server.py review/sua-loi &
//   adb reverse tcp:8765 tcp:8765
//   adb shell pm clear vn.edu.girc.pcttcuongloi.demo   # lần mở đầu, chưa có quyền vị trí
//   flutter test integration_test/review_sua_loi_test.dart -d emulator-5554 --dart-define=DU_LIEU_GIA=true \
//     --dart-define=ANH=truoc   # hoặc ANH=sau
// Tên ảnh: <truoc|sau>_<chỗ sửa>_<trạng thái>. Lỗi ở một bước không dừng các bước sau.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/widgets/app_button.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/core/widgets/app_text_field.dart';
import 'package:pcttcuongloi/features/permissions/permission_page.dart' show rootNavigatorKey;

import 'support/review_kit.dart';

const _anh = String.fromEnvironment('ANH', defaultValue: 'sau');

/// Giữa xóm Bản Cằm. Không làm nóng GPS bằng Google Maps: để thấy app tự lấy được vị trí.
const _naPai = '106.1594 22.28569'; // trong xóm Bản Cằm (chỗ điểm thời tiết "Thôn Bản Cằm")

Finder field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppTextField && w.label == label),
  matching: find.byType(TextField),
);

Finder chip(String label) => find.widgetWithText(AppChip, label);

final sendButton = find.widgetWithText(AppButton, 'Gửi phản ánh');

void rootPop() => rootNavigatorKey.currentState?.maybePop();

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ảnh trước và sau của 7 chỗ sửa', timeout: const Timeout(Duration(minutes: 30)), (tester) async {
    final host = await Host.connect();
    final r = Review(tester, host, prefix: '${_anh}_');
    await r.cmd('font 1.0');
    await r.cmd('net on');
    await r.cmd('rotate 0');
    await r.cmd('geo $_naPai');
    await r.launch();

    // ---------- Lỗi 3: thôn chọn ở lần mở đầu là điểm thời tiết ngay ----------
    await r.step('3_lan_dau', () async {
      if (!await r.waitFor(find.text('Chọn thôn của bạn'))) throw StateError('không mở màn chọn thôn');
      await r.tapText('Bản Cằm');
      await r.tapText('Tiếp tục', wait: 4000);
      if (Review.found(find.text('Để sau'))) await r.tapText('Để sau', wait: 3000);
      if (Review.found(find.text('Bỏ qua'))) await r.tapText('Bỏ qua', wait: 3000);
      if (!await r.waitFor(find.byType(AppTabBar), ms: 10000)) throw StateError('chưa vào Trang chủ');
      await r.settle(5000);
      await r.shot('3_trang_chu_ngay_sau_lan_dau');
      await r.tab('Thời tiết');
      await r.settle(3000);
      await r.shot('3_thoi_tiet_ngay_sau_lan_dau');
    });
    await r.step('3_mat_mang_mo_lai', () async {
      await r.cmd('net off');
      r.api.offline = true;
      await r.launch();
      await r.settle(4000);
      await r.shot('3_trang_chu_mat_mang_mo_lai');
    });
    await r.cmd('net on');
    r.api.offline = false;
    await r.launch();

    // ---------- Lỗi 2 và lỗi 9: chip Cảnh báo, giờ hiệu lực theo ngày chạy ----------
    await r.step('2_tin', () async {
      await r.tab('Tin');
      await r.settle(3000);
      await r.shot('2_tin_hang_chip');
      await r.tap(chip('Cảnh báo'), wait: 3000);
      await r.shot('2_9_chip_canh_bao');
      await r.drag(-700);
      await r.shot('2_9_chip_canh_bao_cuoi');
    });
    await r.step('9_ban_tin', () async {
      await r.go('/tin-tuc/canh-bao/11');
      await r.settle(2500);
      await r.shot('9_ban_tin_dang_hieu_luc');
      await r.go('/tin-tuc/canh-bao/13');
      await r.settle(2500);
      await r.shot('9_ban_tin_chua_hieu_luc');
    });

    // ---------- Lỗi 5: chọn ảnh; lỗi 6: lấy vị trí không cần làm nóng GPS ----------
    await r.go('/them/phan-anh');
    await r.settle(2000);
    for (var i = 1; i <= 3; i++) {
      await r.step('5_chon_anh_lan_$i', () async {
        await r.scrollTo(find.text('Thư viện'));
        await r.tapText('Thư viện', wait: 3000);
        await r.cmd('pick_photo');
        await r.settle(4000);
        await r.scrollTo(find.text('Thư viện'));
        await r.shot('5_da_chon_anh_lan_$i');
      });
    }
    var located = false;
    await r.step('6_vi_tri', () async {
      await r.scrollTo(find.text('Dùng vị trí hiện tại'));
      await r.tapText('Dùng vị trí hiện tại', wait: 2500);
      if (Review.found(find.text('Cho phép'))) {
        await r.tapText('Cho phép', wait: 2500);
        await r.cmd('allow_location');
      }
      final started = DateTime.now();
      final done = find.textContaining(RegExp('^(Đã lấy vị trí|Chưa lấy được vị trí)'));
      await r.waitFor(done, ms: 45000);
      final secs = DateTime.now().difference(started).inSeconds;
      await host.send('log vị trí sau $secs giây');
      await r.scrollTo(find.text('Dùng vị trí hiện tại'));
      await r.shot('6_vi_tri');
      located = Review.found(find.textContaining('Đã lấy vị trí'));
      if (!located) throw StateError('chưa lấy được vị trí sau $secs giây');
    });

    // ---------- Mục 5: hai nút ghim ở đáy màn kết quả ----------
    await r.step('5b_da_gui', () async {
      if (!located) await r.enter(field('Mô tả địa điểm'), 'Đầu xóm, gần cầu tràn');
      await r.hideKeyboard();
      await r.scrollTo(chip('Cây đổ điện đứt'));
      for (var i = 0; i < 3 && !tester.widget<AppChip>(chip('Cây đổ điện đứt')).selected; i++) {
        await r.tap(chip('Cây đổ điện đứt'));
      }
      await r.enter(field('Mô tả sự việc'), 'Cây keo đổ chắn ngang đường liên xóm, gần cầu tràn.');
      await r.hideKeyboard();
      await r.scrollTo(sendButton);
      await r.tap(sendButton, wait: 1000);
      if (!await r.waitFor(find.text('Đã gửi phản ánh'), ms: 30000)) throw StateError('chưa sang màn đã gửi');
      await r.settle(1500);
      await r.shot('5b_da_gui');
    });
    await r.step('5b_da_luu', () async {
      await r.go('/them/phan-anh');
      await r.settle(2000);
      await r.enter(field('Mô tả địa điểm'), 'Đầu xóm, gần cầu tràn');
      await r.hideKeyboard();
      await r.scrollTo(chip('Ngập úng'));
      await r.tap(chip('Ngập úng'));
      await r.enter(field('Mô tả sự việc'), 'Nước ngập qua mặt đường đầu xóm, xe máy không đi được.');
      await r.hideKeyboard();
      await r.cmd('net off');
      r.api.offline = true;
      await r.scrollTo(sendButton);
      await r.tap(sendButton, wait: 4000);
      await r.shot('5b_da_luu');
    });
    await r.cmd('net on');
    r.api.offline = false;

    // ---------- Cỡ chữ 200%: lỗi 4 và mục 5 ----------
    await r.cmd('font 2.0');
    await r.launch();
    await r.step('4_bang_goi_khan_cap_200', () async {
      await r.tapLabel(RegExp('Gọi khẩn cấp'), wait: 2000);
      await r.shot('4_bang_goi_khan_cap_200');
      rootPop();
      await r.settle();
    });
    await r.step('4_tro_ly_danh_ba_200', () async {
      await r.go('/them/tro-ly');
      await r.settle(2000);
      await r.enter(find.byType(TextField).hitTestable(), 'Thấy dấu hiệu sạt lở thì làm gì?');
      await r.tapLabel('Gửi câu hỏi', wait: 4000);
      await r.hideKeyboard();
      await r.scrollTo(find.text('Cấp cứu y tế'));
      await r.shot('4_tro_ly_danh_ba_200');
    });
    await r.step('5b_da_gui_200', () async {
      await r.go('/them/phan-anh-xong?ma=R8MQ4TZH');
      await r.settle(2000);
      await r.shot('5b_da_gui_200');
      await r.go('/them/phan-anh-da-luu?luc=2026-12-12T09:30:00&anh=2');
      await r.settle(2000);
      await r.shot('5b_da_luu_200');
    });
    await r.cmd('font 1.0');

    for (final line in r.results) {
      debugPrint('REVIEW KQ $line');
      await host.send('log KQ $line');
    }
    for (final e in r.appErrors) {
      debugPrint('REVIEW KQ LỖI APP $e');
      await host.send('log LỖI APP $e');
    }
    r.restoreErrorHandler();
    await host.close();
  });
}
