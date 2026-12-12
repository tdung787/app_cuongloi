// Đợt kiểm thử toàn app trên máy ảo, bản thử nghiệm (DU_LIEU_GIA=true). Chạy:
//   python3 tool/review/shot_server.py review/<commit>/may_ao &
//   adb reverse tcp:8765 tcp:8765
//   flutter test integration_test/review_demo_test.dart -d emulator-5554 --dart-define=DU_LIEU_GIA=true
// Mỗi bước chụp cả màn hình máy ảo (qua adb), lỗi ở một bước không dừng các bước sau.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/widgets/app_button.dart';
import 'package:pcttcuongloi/core/widgets/app_chip.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/core/widgets/app_text_field.dart';
import 'package:pcttcuongloi/features/home/data/home_repository.dart';
import 'package:pcttcuongloi/features/permissions/permission_page.dart' show rootNavigatorKey;
import 'package:pcttcuongloi/features/warnings/data/warning_repository.dart';

import 'support/review_kit.dart';

const _pkg = 'vn.edu.girc.pcttcuongloi.demo';

/// _outside: ngoài xã (TP Thái Nguyên); _naPai: trong xóm Bản Cằm; _near121: cách điểm sạt lở #121 (Cao) 150 m về phía bắc.
const _outside = '105.8442 21.5928';
const _naPai = '106.1594 22.28569'; // trong xóm Bản Cằm (chỗ điểm thời tiết "Thôn Bản Cằm")
const _near121 = '106.141712 22.332764';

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

  testWidgets('kiểm thử toàn app, bản thử nghiệm', timeout: const Timeout(Duration(minutes: 60)), (tester) async {
    final host = await Host.connect();
    final r = Review(tester, host, prefix: '');
    await r.cmd('font 1.0');
    await r.cmd('net on');
    await r.cmd('rotate 0');
    await r.cmd('geo $_outside');
    await r.launch();

    // ---------- 8. Lần mở đầu ----------
    await r.step('08_lan_dau_chon_thon', () async {
      if (!await r.waitFor(find.text('Chọn thôn của bạn'))) throw StateError('không mở màn chọn thôn');
      await r.shot('08_lan_dau_chon_thon');
    });
    await r.step('17_xin_quyen_vi_tri', () async {
      await r.cmd('geo $_outside $_pkg'); // làm nóng GPS máy ảo ở ngoài xã
      await r.tapText('Dùng vị trí của tôi');
      await r.shot('17_man_giai_thich_vi_tri');
      await r.tapText('Cho phép', wait: 2500);
      await r.shot('17_hop_thoai_he_thong');
      await r.cmd('allow_location');
      await r.settle(3000);
    });
    await r.step('08_ngoai_xa', () async {
      final outside = find.text('Bạn đang ở ngoài xã Cường Lợi');
      if (!await r.waitFor(outside, ms: 20000)) {
        await r.shot('08_lan_dau_chua_lay_duoc_vi_tri');
        // Thử lại một lần sau khi làm nóng GPS (yêu cầu vị trí đầu tiên có thể hết 15 giây chờ).
        await r.cmd('geo $_outside $_pkg');
        await r.tapText('Dùng vị trí của tôi');
        if (!await r.waitFor(outside, ms: 20000)) throw StateError('không báo ở ngoài xã');
      }
      await r.shot('08_lan_dau_ngoai_xa');
    });
    await r.step('08_dung_vi_tri_trong_xa', () async {
      await r.cmd('geo $_naPai $_pkg');
      await r.tapText('Dùng vị trí của tôi');
      await r.settle(6000);
      await r.shot('08_lan_dau_tu_chon_thon');
      final next = find.widgetWithText(AppButton, 'Tiếp tục');
      if (tester.widget<AppButton>(next).onPressed == null) {
        await r.tapText('Bản Cằm'); // không tự chọn được: chọn tay để đi tiếp
        throw StateError('không tự chọn thôn theo vị trí, đã chọn tay');
      }
    });
    await r.step('08_xong_lan_dau', () async {
      if (Review.found(find.text('Tiếp tục'))) await r.tapText('Tiếp tục', wait: 4000);
      if (Review.found(find.text('Để sau'))) await r.tapText('Để sau', wait: 3000);
      if (Review.found(find.text('Bỏ qua'))) await r.tapText('Bỏ qua', wait: 3000);
      if (!await r.waitFor(find.byType(AppTabBar), ms: 10000)) throw StateError('chưa vào Trang chủ');
    });

    // ---------- 1. Trang chủ ----------
    await r.step('01_trang_chu_cap2', () async {
      await r.go('/');
      await r.settle(5000);
      await r.shot('01_trang_chu_cap2');
      await r.drag(-600);
      await r.shot('01_trang_chu_cap2_giua');
      await r.drag(-900);
      await r.shot('01_trang_chu_cap2_cuoi');
      await r.drag(3000);
    });
    await r.step('01_bang_goi_khan_cap', () async {
      await r.tapText('Gọi khẩn cấp');
      await r.shot('01_bang_goi_khan_cap');
      rootPop();
      await r.settle();
    });
    await r.step('01_trang_chu_khong_canh_bao', () async {
      r.api.warnings = [];
      await refreshWarnings(r);
      await r.shot('01_trang_chu_khong_canh_bao');
      r.api.warnings = null;
      await refreshWarnings(r);
    });
    await r.step('01_trang_chu_mat_mang', () async {
      await r.cmd('net off');
      r.api.offline = true;
      await r.launch(); // mở lại app khi mất mạng: hiện dữ liệu đã lưu kèm giờ
      await r.shot('01_trang_chu_mat_mang');
    });
    await r.step('07_tin_mat_mang', () async {
      await r.tab('Tin');
      await r.shot('04_tin_mat_mang');
      await r.tab('Bản đồ');
      await r.settle(3000);
      await r.shot('02_ban_do_mat_mang');
      await r.tap(fab(LucideIcons.layers));
      await r.shot('02_ban_do_mat_mang_bang_lop');
      rootPop();
    });
    await r.cmd('net on');
    r.api.offline = false;
    await r.launch();

    // ---------- 3. Thời tiết ----------
    await r.step('03_thoi_tiet', () async {
      await r.tab('Thời tiết');
      await r.settle(4000);
      await r.shot('03_thoi_tiet');
      await r.tapText('Thôn Bản Cằm');
      await r.settle(3000);
      await r.shot('03_thoi_tiet_khu_vuc_4');
      await r.scrollTo(find.text('48 giờ'));
      await r.tapText('48 giờ');
      await r.shot('03_bieu_do_48_gio');
      final chart = find.text('48 giờ');
      // Chạm, giữ, kéo trên biểu đồ để hiện số liệu từng giờ.
      final box = tester.getCenter(chart) + const Offset(0, 160);
      final g = await tester.startGesture(box);
      await r.settle(500);
      await g.moveBy(const Offset(60, 0));
      await r.settle(500);
      await r.shot('03_bieu_do_cham_keo');
      await g.up();
      await r.tapText('3 ngày');
      await r.shot('03_bieu_do_3_ngay');
      await r.scrollTo(find.text('So sánh các điểm'));
      await r.drag(-250);
      await r.shot('03_7_ngay_so_sanh');
    });
    await r.step('01_the_thoi_tiet_7_ngay', () async {
      await r.tab('Trang chủ');
      await r.scrollTo(find.text('7 ngày'));
      await r.tapText('7 ngày');
      await r.shot('01_the_thoi_tiet_7_ngay');
    });

    // ---------- 4. Tin và cảnh báo ----------
    await r.step('04_tin_danh_sach', () async {
      await r.tab('Tin');
      await r.settle(3000);
      await r.shot('04_tin_tat_ca');
      await r.tap(chip('Cảnh báo'));
      await r.shot('04_tin_chip_canh_bao');
      await r.tap(chip('Chỉ đạo'));
      await r.shot('04_tin_chip_chi_dao');
      await r.tap(chip('Tất cả'));
    });
    await r.step('04_tin_tim', () async {
      await r.enter(find.byType(TextField).hitTestable(), 'sạt lở');
      await r.settle(2500);
      await r.shot('04_tin_tim_sat_lo');
      await r.enter(find.byType(TextField).hitTestable(), 'sat lo');
      await r.settle(2500);
      await r.shot('04_tin_tim_khong_dau_khong_co');
      await r.tapLabel('Xoá chữ tìm');
      await r.hideKeyboard();
    });
    await r.step('04_bai_viet_pdf', () async {
      final title = find.text('Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi');
      await r.scrollTo(title);
      await r.tap(title, wait: 3000);
      await r.shot('04_bai_viet');
      await r.scrollTo(find.bySemanticsLabel(RegExp('^Tệp ')));
      await r.shot('04_bai_viet_tep_pdf');
      await r.tapLabel('Cỡ chữ');
      await r.shot('04_bai_viet_co_chu');
      rootPop();
      await r.settle();
      await r.tapLabel(RegExp('^Tệp '), wait: 5000);
      await r.shot('04_mo_pdf');
      await r.cmd('resume $_pkg');
      await r.settle(2000);
      await r.tapLabel('Chia sẻ', wait: 3000);
      await r.shot('04_chia_se');
      await r.cmd('back');
      await r.settle();
    });
    await r.step('09_ban_tin_hieu_luc', () async {
      await r.go('/tin-tuc/canh-bao/12');
      await r.settle(2500);
      await r.shot('09_ban_tin_dang_hieu_luc');
      await r.drag(-800);
      await r.shot('09_ban_tin_dang_hieu_luc_cuoi');
    });
    await r.step('09_ban_tin_chua_hieu_luc', () async {
      await r.go('/tin-tuc');
      await r.tap(chip('Cảnh báo'));
      await r.shot('09_danh_sach_canh_bao_chua_hieu_luc');
      await r.go('/tin-tuc/canh-bao/13');
      await r.settle(2500);
      await r.shot('09_ban_tin_chua_hieu_luc');
    });
    await r.step('09_ban_tin_thu_hoi', () async {
      await r.go('/tin-tuc/canh-bao/10');
      await r.settle(2500);
      await r.shot('09_ban_tin_da_thu_hoi');
    });
    await r.step('13_cam_nang', () async {
      await r.go('/them');
      await r.tapText('Cẩm nang ứng phó', wait: 3000);
      await r.shot('13_cam_nang');
    });

    // ---------- 5, 10, 12. Phản ánh ----------
    await r.step('05_form_loi', () async {
      await r.go('/them/phan-anh');
      await r.settle(2500);
      await r.shot('05_form_trong');
      await r.enter(field('Mô tả sự việc'), 'Cây');
      await r.hideKeyboard();
      await r.tap(sendButton, wait: 2000);
      await r.shot('05_form_loi');
    });
    await r.step('05_chon_anh', () async {
      await r.scrollTo(find.text('Thư viện'));
      await r.tapText('Thư viện', wait: 3000);
      await r.shot('05_trinh_chon_anh');
      await r.cmd('pick_photo');
      await r.settle(5000);
      await r.shot('05_da_chon_anh');
    });
    await r.step('05_gui_thanh_cong', () async {
      await r.tapText('Dùng vị trí hiện tại', wait: 6000);
      await r.shot('05_da_lay_vi_tri');
      await r.scrollTo(chip('Cây đổ điện đứt'));
      await r.tap(chip('Cây đổ điện đứt'));
      await r.enter(field('Mô tả sự việc'), 'Cây keo đổ chắn ngang đường liên xóm, gần cầu tràn.');
      await r.hideKeyboard();
      await r.tap(sendButton, wait: 5000);
      await r.shot('05_gui_thanh_cong');
    });
    await r.step('12_gui_khi_mat_mang', () async {
      await r.go('/them/phan-anh');
      await r.enter(field('Mô tả địa điểm'), 'Đầu xóm, gần cầu tràn');
      await r.hideKeyboard();
      await r.scrollTo(chip('Ngập úng'));
      await r.tap(chip('Ngập úng'));
      await r.enter(field('Mô tả sự việc'), 'Nước ngập qua mặt đường đầu xóm, xe máy không đi được.');
      await r.hideKeyboard();
      await r.cmd('net off');
      r.api.offline = true;
      await r.tap(sendButton, wait: 4000);
      await r.shot('12_da_luu_cho_gui');
      await r.go('/them');
      await r.shot('12_tab_them_so_dem');
      await r.go('/them/phan-anh-cua-toi');
      await r.shot('12_dang_cho_gui');
    });
    await r.step('12_co_mang_tu_gui', () async {
      await r.cmd('net on');
      r.api.offline = false;
      await r.cmd('resume $_pkg'); // quay lại app: app tự gửi phản ánh còn chờ
      await r.settle(5000);
      await r.shot('12_co_mang_lai_tu_gui');
    });
    await r.step('10_phan_anh_cua_toi', () async {
      await r.go('/them/phan-anh-cua-toi');
      await r.settle(3000);
      await r.shot('10_phan_anh_cua_toi');
      final cards = find.textContaining(RegExp(r'^[A-Z0-9]{8}$'));
      await r.tap(cards, wait: 3000);
      await r.shot('10_chi_tiet');
    });
    await r.step('10_tra_ma', () async {
      await r.go('/them/phan-anh-cua-toi');
      await r.enter(find.byType(TextField).hitTestable(), 'K7P2QX9M');
      await r.tapText('Tra cứu', wait: 3000);
      await r.shot('10_tra_ma');
    });

    // ---------- 7, 14, 16, 6. Thêm ----------
    await r.step('07_them', () async {
      await r.go('/them');
      await r.settle(2000);
      await r.shot('07_them');
      await r.go('/them/thon');
      await r.shot('07_thon_cua_ban');
      await r.go('/them/gioi-thieu');
      await r.shot('16_gioi_thieu');
      await r.drag(-800);
      await r.shot('16_gioi_thieu_cuoi');
    });
    await r.step('14_anh_video', () async {
      await r.go('/them/anh-video');
      await r.settle(3000);
      await r.shot('14_album');
      await r.go('/them/anh-video?tab=video');
      await r.settle(3000);
      await r.shot('14_video');
      await r.go('/them/anh-video/dien-tap-ung-pho-sat-lo-khu-vuc-4');
      await r.settle(3000);
      await r.shot('14_trong_album');
      await r.tapLabel(RegExp(r'^Ảnh 1 trên \d+, xem toàn màn hình'), wait: 3000);
      await r.shot('14_xem_anh_toan_man');
      await r.cmd('rotate 1');
      await r.settle(2500);
      await r.shot('14_xem_anh_xoay_ngang');
      await r.cmd('rotate 0');
      await r.settle(2000);
      await r.tapLabel('Đóng');
    });
    await r.step('06_tro_ly', () async {
      await r.go('/them/tro-ly');
      await r.settle(2000);
      await r.shot('06_tro_ly_chua_hoi');
      await r.enter(find.byType(TextField).hitTestable(), 'Thấy dấu hiệu sạt lở thì làm gì?');
      await r.tapLabel('Gửi câu hỏi', wait: 4000);
      await r.shot('06_tro_ly_danh_ba');
      await r.enter(find.byType(TextField).hitTestable(), 'Hỏi gì đó');
      await r.tapLabel('Gửi câu hỏi', wait: 4000);
      await r.hideKeyboard();
      await r.shot('06_tro_ly_du_phong');
    });

    // ---------- 2, 11. Bản đồ ----------
    await r.step('02_ban_do', () async {
      await r.go('/ban-do');
      await r.settle(5000);
      await r.shot('02_ban_do_chua_bat_luoi');
      await r.tap(chip('Sạt lở'), wait: 4000);
      await r.shot('02_sat_lo_thu_gon');
      await r.tapLabel('Mở rộng thanh thời gian');
      await r.shot('02_sat_lo_mo_rong');
      await r.tapLabel('Phát', wait: 3000);
      await r.shot('02_dang_phat');
      await r.tapLabel(RegExp('^Tốc độ'));
      await r.tapLabel(RegExp('^Tốc độ'));
      await r.shot('02_dang_phat_4x');
      await r.tapLabel(RegExp('^(Dừng|Tạm dừng)'));
      await r.tapLabel('Thu gọn thanh thời gian');
    });
    await r.step('02_bang_lop', () async {
      await r.tap(fab(LucideIcons.layers));
      await r.shot('02_bang_lop_thien_tai');
      await r.tapText('Nền');
      await r.shot('02_bang_lop_nen');
      await r.tapText('Vệ tinh', wait: 3000);
      await r.shot('02_nen_ve_tinh');
      await r.tapText('Địa hình', wait: 3000);
      await r.shot('02_nen_dia_hinh');
      await r.tapText('Đường', wait: 3000);
      await r.tapText('Đầu vào');
      await r.shot('02_bang_lop_dau_vao');
      rootPop();
      await r.settle();
    });
    await r.step('11_chu_giai', () async {
      await r.tap(fab(LucideIcons.list));
      await r.shot('11_chu_giai');
      rootPop();
      await r.settle();
    });
    await r.step('11_tim_kiem', () async {
      await r.tapLabel('Tìm kiếm');
      await r.enter(find.byType(TextField).hitTestable(), '#121');
      await r.settle(1500);
      await r.shot('11_tim_co_ket_qua');
      await r.tap(find.textContaining('#121').hitTestable().last, wait: 4000);
      await r.shot('02_chi_tiet_diem_nua');
      await tester.drag(find.textContaining('#121').hitTestable().first, const Offset(0, -500));
      await r.settle(1500);
      await r.shot('02_chi_tiet_diem_toan_man');
      rootPop();
      await r.settle();
      await r.tapLabel('Tìm kiếm');
      await r.enter(find.byType(TextField).hitTestable(), 'cầu treo xyz');
      await r.settle(1500);
      await r.shot('11_tim_khong_ket_qua');
      await r.tapText('Huỷ');
    });
    await r.step('02_vi_tri_cua_toi', () async {
      await r.tap(fab(LucideIcons.locateFixed), wait: 4000);
      await r.shot('02_vi_tri_cua_toi');
    });

    // ---------- 19. Vùng nguy hiểm ----------
    await r.step('19_dai_nhac_trang_chu', () async {
      r.api.warnings = [];
      await refreshWarnings(r);
      await r.cmd('geo $_near121 $_pkg');
      await r.settle(5000);
      await r.go('/');
      await r.settle(3000);
      await r.shot('19_trang_chu_dai_nhac');
      await r.go('/ban-do');
      await r.settle(3000);
      await r.tap(fab(LucideIcons.locateFixed), wait: 4000);
      await r.shot('19_ban_do_dai_canh_bao');
    });
    await r.step('19_hop_bao_cap_2', () async {
      await r.go('/');
      r.api.warnings = [warningJson(id: 9001, cap: 2)];
      await refreshWarnings(r);
      await r.waitFor(find.text('Bạn đang ở trong vùng cảnh báo'), ms: 10000);
      await r.shot('19_hop_bao_cap_2');
      await r.tapText('Đóng');
      await refreshWarnings(r);
      await r.settle(3000);
      if (find.text('Bạn đang ở trong vùng cảnh báo').evaluate().isNotEmpty) {
        throw StateError('hộp báo cấp 2 hiện lần thứ hai');
      }
      await r.shot('19_cap_2_khong_bao_lai');
    });
    await r.step('19_man_khan_cap_3', () async {
      r.api.warnings = [warningJson(id: 9002, cap: 3)];
      await refreshWarnings(r);
      if (!await r.waitFor(find.text('Tôi đã an toàn'), ms: 10000)) throw StateError('không bật màn khẩn');
      await r.shot('19_man_khan');
      await r.tapText('Tắt âm báo');
      await r.shot('19_man_khan_tat_am');
      await r.tapText('Tôi đã an toàn', wait: 2500);
      await r.shot('19_toi_da_an_toan');
    });
    r.api.warnings = null;
    await r.cmd('geo $_naPai');
    await refreshWarnings(r);

    // ---------- Cỡ chữ 200% ----------
    await r.cmd('font 2.0');
    await r.launch();
    Future<void> big(String name, String path, {int wait = 3500}) => r.step('200_$name', () async {
      await r.go(path);
      await r.settle(wait);
      await r.shot('200_$name');
    });
    await big('01_trang_chu', '/');
    await r.step('200_01_bang_goi_khan_cap', () async {
      await r.tapLabel(RegExp('Gọi khẩn cấp'));
      await r.shot('200_01_bang_goi_khan_cap');
      rootPop();
      await r.settle();
    });
    await big('03_thoi_tiet', '/thoi-tiet');
    await big('04_tin', '/tin-tuc');
    await big('04_bai_viet', '/tin-tuc/ban-tin-du-bao-thoi-tiet-3-ngay-toi');
    await big('09_ban_tin', '/tin-tuc/canh-bao/12');
    await big('05_form', '/them/phan-anh');
    await big('10_phan_anh_cua_toi', '/them/phan-anh-cua-toi');
    await big('07_them', '/them');
    await big('06_tro_ly', '/them/tro-ly');
    await big('14_album', '/them/anh-video');
    await big('02_ban_do', '/ban-do', wait: 5000);
    await r.step('200_02_sat_lo_mo_rong', () async {
      // Lớp đã chọn được lưu: chỉ bật khi chưa có thanh thời gian (chạm lại chip là tắt).
      if (!Review.found(find.bySemanticsLabel('Mở rộng thanh thời gian'))) await r.tap(chip('Sạt lở'), wait: 3000);
      await r.tapLabel('Mở rộng thanh thời gian');
      await r.shot('200_02_sat_lo_mo_rong');
    });
    await r.cmd('font 1.0');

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

/// Như kéo để tải lại: tải lại bản tin và Trang chủ ngay, không chờ hết hạn bộ nhớ đệm.
Future<void> refreshWarnings(Review r) async {
  await r.container.read(warningsProvider.notifier).refresh();
  await r.container.read(homeProvider.notifier).refresh();
  await r.settle(2500);
}
