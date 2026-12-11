import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_header.dart';
import '../emergency/emergency_sheet.dart';
import '../reports/presentation/report_widgets.dart';

/// Navigator gốc của app (ngoài khung 5 tab): màn xin quyền phủ cả thanh tab, như ảnh 25.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Quyền có màn giải thích trước hộp thoại của hệ điều hành (mục 17).
enum AppPermission {
  /// Bản đầu chưa có thông báo đẩy nên chưa dùng; giữ chữ để bật lại khi có.
  notification(
    LucideIcons.bell,
    'Nhận cảnh báo thiên tai',
    'Khi xã phát cảnh báo sạt lở, lũ quét hay mưa lớn ở thôn của bạn, app báo ngay, kể cả khi bạn không mở app.',
  ),
  location(
    LucideIcons.mapPin,
    'Tìm khu sơ tán gần bạn',
    'App dùng vị trí để chỉ khu sơ tán gần nhất và ghi chỗ xảy ra sự việc khi bạn gửi phản ánh. '
        'Vị trí chỉ được gửi đi khi bạn gửi phản ánh.',
  ),
  camera(LucideIcons.camera, 'Chụp ảnh hiện trường', 'Ảnh giúp cán bộ xã thấy rõ sự việc và xử lý nhanh hơn.');

  const AppPermission(this.icon, this.title, this.body);

  final IconData icon;
  final String title;
  final String body;
}

/// Hiện màn giải thích; true là người dùng bấm "Cho phép" (hoặc "Mở cài đặt" khi [blocked]).
typedef PermissionPrompt = Future<bool> Function(AppPermission permission, {required bool blocked});

Future<bool> showPermissionPage(AppPermission permission, {required bool blocked}) async {
  final nav = rootNavigatorKey.currentState;
  if (nav == null) return true; // chưa có giao diện: để hệ điều hành tự hỏi
  final ok = await nav.push<bool>(
    MaterialPageRoute(
      builder: (_) => PermissionPage(permission: permission, blocked: blocked),
    ),
  );
  return ok ?? false;
}

/// Tách ra để test thay bằng bản giả không mở màn.
final permissionPromptProvider = Provider<PermissionPrompt>((ref) => showPermissionPage);

/// Màn xin quyền đứng riêng: thanh tiêu đề, không có thanh tab (ảnh 25, 26).
class PermissionPage extends StatelessWidget {
  const PermissionPage({super.key, required this.permission, required this.blocked});

  final AppPermission permission;
  final bool blocked;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        AppHeader(onEmergency: () => showEmergencySheet(context)),
        Expanded(
          child: PermissionExplainer(
            permission: permission,
            blocked: blocked,
            onAllow: () => Navigator.pop(context, true),
            onLater: () => Navigator.pop(context, false),
          ),
        ),
      ],
    ),
  );
}

/// Phần thân của màn xin quyền: icon 32 trong ô 96 nền cham-50, tiêu đề h2, đoạn body-lg,
/// nút "Cho phép" và nút chữ "Để sau" ở đáy. Đã từ chối hẳn thì nút chính là "Mở cài đặt".
/// Dùng chung cho màn riêng và bước "Cho phép vị trí" của lần mở đầu.
class PermissionExplainer extends StatelessWidget {
  const PermissionExplainer({
    super.key,
    required this.permission,
    required this.blocked,
    required this.onAllow,
    required this.onLater,
  });

  final AppPermission permission;
  final bool blocked;
  final VoidCallback onAllow;
  final VoidCallback onLater;

  static const _textInset = AppSpace.section + AppSpace.gap; // đo trên ảnh 24: đoạn giải thích rộng khoảng 296

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.section, AppSpace.screen, AppSpace.section),
            child: Column(
              children: [
                const Spacer(),
                Center(
                  child: ExcludeSemantics(
                    child: ResultIcon(icon: permission.icon, background: AppColors.cham50, color: AppColors.primary),
                  ),
                ),
                const SizedBox(height: AppSpace.section),
                Semantics(
                  header: true,
                  child: Text(permission.title, textAlign: TextAlign.center, style: AppText.h2),
                ),
                const SizedBox(height: AppSpace.cardGap),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _textInset - AppSpace.screen),
                  child: Text(
                    permission.body,
                    textAlign: TextAlign.center,
                    style: AppText.bodyLg.copyWith(color: AppColors.ink2),
                  ),
                ),
                const Spacer(flex: 2),
                const SizedBox(height: AppSpace.section),
                SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    label: blocked ? 'Mở cài đặt' : 'Cho phép',
                    icon: blocked ? LucideIcons.settings : null,
                    onPressed: onAllow,
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                AppButton(label: 'Để sau', variant: AppButtonVariant.text, onPressed: onLater),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
