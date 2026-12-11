import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/back_link.dart';
import '../../core/widgets/pressable.dart';

/// Phiên bản app, giữ bằng `version` trong pubspec.yaml (test/about_test.dart kiểm tra).
const appVersion = '0.1.0';

const _sources = [
  'Thời tiết: Open-Meteo (CC BY 4.0)',
  'Icon: Lucide (ISC)',
  'Phông chữ: Be Vietnam Pro (OFL)',
  'Bản đồ nền: Google Maps',
];

/// Giới thiệu (mục 16, ảnh 31).
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  Future<void> _openPrivacy(BuildContext context) async {
    final ok = await launchUrl(Pending.privacyPolicy, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && context.mounted) showAppSnackBar(context, 'Không mở được trang. Kiểm tra kết nối mạng.');
  }

  @override
  Widget build(BuildContext context) {
    Widget section(String label, Widget value) => Padding(
      padding: const EdgeInsets.all(AppSpace.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.bodySm.copyWith(color: AppColors.muted)),
          const SizedBox(height: AppSpace.xs),
          value,
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.section),
      children: [
        const BackLink(label: 'Thêm', fallback: '/them'),
        const SizedBox(height: AppSpace.section),
        const Center(child: ExcludeSemantics(child: Pending.communeLogo ?? _LogoPlaceholder())),
        const SizedBox(height: AppSpace.card),
        Semantics(
          header: true,
          child: Text('PCTT Cường Lợi', textAlign: TextAlign.center, style: AppText.h2),
        ),
        const SizedBox(height: AppSpace.xs),
        Text(
          'Phiên bản $appVersion',
          textAlign: TextAlign.center,
          style: AppText.bodySm.copyWith(color: AppColors.ink2),
        ),
        const SizedBox(height: AppSpace.section),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.base100,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              section('Đơn vị quản lý', Text('UBND xã Cường Lợi', style: AppText.body)),
              const Divider(height: 1),
              section(
                'Đơn vị thực hiện',
                Text('Trung tâm Nghiên cứu tin học, Trường ĐH Nông Lâm, ĐH Thái Nguyên', style: AppText.body),
              ),
              const Divider(height: 1),
              section(
                'Nguồn dữ liệu và giấy phép',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final s in _sources) Text(s, style: AppText.body)],
                ),
              ),
              const Divider(height: 1),
              _LinkRow(
                label: 'Giấy phép mã nguồn mở',
                icon: LucideIcons.chevronRight,
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'PCTT Cường Lợi',
                  applicationVersion: appVersion,
                ),
              ),
              const Divider(height: 1),
              _LinkRow(
                label: 'Chính sách quyền riêng tư',
                icon: LucideIcons.externalLink,
                semanticLabel: 'Chính sách quyền riêng tư, mở trình duyệt',
                onPressed: () => _openPrivacy(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.label, required this.icon, required this.onPressed, this.semanticLabel});

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    radius: 0,
    semanticLabel: semanticLabel ?? label,
    builder: (context, pressed) => Container(
      color: pressed ? AppColors.cham50 : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.cardGap),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: AppText.button.copyWith(color: AppColors.primary)),
          ),
          const SizedBox(width: AppSpace.gap),
          Icon(icon, size: AppSize.icon, color: AppColors.primary),
        ],
      ),
    ),
  );
}

/// Vòng tròn nét liền màu line, giữ chỗ cho logo xã.
class _LogoPlaceholder extends StatelessWidget {
  const _LogoPlaceholder();

  @override
  Widget build(BuildContext context) => Container(
    width: AppSize.logo,
    height: AppSize.logo,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.cham50,
      border: Border.all(color: AppColors.cham200),
    ),
    child: const Icon(LucideIcons.landmark, size: AppSize.resultIconGlyph, color: AppColors.cham500),
  );
}
