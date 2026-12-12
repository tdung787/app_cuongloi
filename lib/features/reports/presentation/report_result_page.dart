import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_snackbar.dart';
import 'report_widgets.dart';

/// Chép mã phản ánh và báo đã chép.
Future<void> copyReportCode(BuildContext context, String code) async {
  await Clipboard.setData(ClipboardData(text: code));
  if (context.mounted) showAppSnackBar(context, 'Đã sao chép mã $code.');
}

/// Ảnh 15: gửi xong, mã phản ánh cỡ lớn. [code] null là ảnh 16: mất mạng, đã lưu vào hàng chờ.
class ReportResultPage extends StatelessWidget {
  const ReportResultPage.sent({super.key, required String this.code}) : savedAt = null, photos = 0;

  const ReportResultPage.saved({super.key, required DateTime this.savedAt, required this.photos}) : code = null;

  final String? code;
  final DateTime? savedAt;
  final int photos;

  @override
  Widget build(BuildContext context) {
    final code = this.code;
    final content = ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.section, AppSpace.screen, AppSpace.section),
      children: [
        if (code != null) ...[
          Center(
            child: ResultIcon(icon: LucideIcons.check, background: CapLevel.c0.soft, color: AppColors.success),
          ),
          const SizedBox(height: AppSpace.card),
          Semantics(
            header: true,
            child: Text('Đã gửi phản ánh', textAlign: TextAlign.center, style: AppText.h3),
          ),
          const SizedBox(height: AppSpace.card),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: AppSpace.gap),
            padding: const EdgeInsets.all(AppSpace.card),
            decoration: BoxDecoration(
              color: AppColors.base100,
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Column(
              children: [
                Text('Mã phản ánh của bạn', style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                const SizedBox(height: AppSpace.xs),
                // Đọc từng ký tự cho dễ ghi lại.
                Semantics(
                  label: 'Mã ${code.split('').join(' ')}',
                  excludeSemantics: true,
                  // Luôn một dòng: chữ to thì mã thu nhỏ cho vừa chiều ngang, không ngắt giữa mã.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SelectableText(code, style: AppText.reportCode, maxLines: 1),
                  ),
                ),
                const SizedBox(height: AppSpace.gap),
                AppButton(
                  label: 'Sao chép mã',
                  icon: LucideIcons.copy,
                  variant: AppButtonVariant.outline,
                  size: AppButtonSize.small,
                  onPressed: () => copyReportCode(context, code),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.section),
          Text(
            'Mã đã được lưu vào “Phản ánh của tôi”. Dùng mã này để xem xã đã xử lý tới đâu.',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.ink2),
          ),
        ] else ...[
          const SizedBox(height: AppSpace.section * 3),
          Center(
            child: ResultIcon(icon: LucideIcons.wifiOff, background: CapLevel.c1.soft, color: CapLevel.c1.ink),
          ),
          const SizedBox(height: AppSpace.section),
          Semantics(
            header: true,
            child: Text('Đã lưu phản ánh.', textAlign: TextAlign.center, style: AppText.h3),
          ),
          const SizedBox(height: AppSpace.cardGap),
          Text(
            'Lưu lúc ${hhmmDdmm(savedAt!)}${photos == 0 ? '' : ' · kèm $photos ảnh'}',
            textAlign: TextAlign.center,
            style: AppText.bodySm.copyWith(color: AppColors.ink2),
          ),
          const SizedBox(height: AppSpace.cardGap),
          Text(
            'App sẽ tự gửi khi có mạng.',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.ink2),
          ),
        ],
      ],
    );
    // Hai nút ghim ở đáy màn, luôn thấy mà không cần cuộn (cả khi chữ to, khi có dải bản thử).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: content),
        MediaQuery.withClampedTextScaling(
          // Như thanh nút của chi tiết bản tin: ở cỡ chữ 200% hai nút không chiếm hết chỗ của mã phản ánh.
          maxScaleFactor: AppSize.barTextScaleMax,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.gap, AppSpace.screen, AppSpace.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppButton(label: 'Xem phản ánh của tôi', onPressed: () => context.go('/them/phan-anh-cua-toi')),
                const SizedBox(height: AppSpace.xs),
                AppButton(label: 'Về Trang chủ', variant: AppButtonVariant.text, onPressed: () => context.go('/')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
