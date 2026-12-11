import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/share.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_tag.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/state_views.dart';
import '../../catalog/data/catalog_repository.dart';
import '../data/warning_repository.dart';
import '../domain/warning.dart';

/// "Từ 18:00 08/12 đến 18:00 18/12".
String validityText(Warning w) =>
    'Từ ${hhmm(w.validFrom)} ${ddmm(w.validFrom)} đến ${hhmm(w.validTo)} ${ddmm(w.validTo)}';

/// Chữ gửi qua bảng chia sẻ: đủ để đọc trong tin nhắn mà không cần mở app.
String warningShareText(Warning w) => [
  '${w.level.label}: ${w.title}',
  'Trạng thái: ${w.status.label}',
  'Hiệu lực: ${validityText(w)}',
  'Khu vực: ${w.areaText}',
  'Khuyến cáo:',
  for (final s in w.adviceSteps) '- $s',
  '${w.source}, phát lúc ${hhmmDdmm(w.issuedAt)}',
].join('\n');

/// Chi tiết bản tin cảnh báo (mục 9): đọc được việc cần làm trong 5 giây đầu.
class WarningDetailPage extends ConsumerWidget {
  const WarningDetailPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warnings = ref.watch(warningsProvider);
    final myHamlet = ref.watch(myHamletProvider).value;
    final list = warnings.value?.data;
    final w = list?.where((w) => w.id == id).firstOrNull;
    const back = BackLink(label: 'Tin và cảnh báo', fallback: '/tin-tuc');

    if (w == null) {
      return ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.section),
        children: [
          back,
          Padding(
            padding: const EdgeInsets.all(AppSpace.screen),
            child: switch (list) {
              _ when list != null => const EmptyState('Không tìm thấy bản tin này. Bản tin có thể đã bị gỡ.'),
              _ when warnings.hasError => ErrorRetry(onRetry: () => ref.read(warningsProvider.notifier).refresh()),
              _ => const SkeletonCard(height: 480),
            },
          ),
        ],
      );
    }

    final offline = warnings.value!.offline;
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.read(warningsProvider.notifier).refresh(),
            color: AppColors.primary,
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpace.section),
              children: [
                if (offline) OfflineBanner(dataTime: warnings.value!.savedAt),
                back,
                _LevelBand(w),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.card, AppSpace.screen, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(header: true, child: Text(w.title, style: AppText.h1)),
                      const SizedBox(height: AppSpace.cardGap),
                      _Validity(w),
                      const SizedBox(height: AppSpace.card),
                      Text('Khu vực', style: AppText.fieldLabel.copyWith(color: AppColors.ink2)),
                      const SizedBox(height: AppSpace.gap),
                      _Areas(w, myHamlet: myHamlet),
                      const SizedBox(height: AppSpace.card),
                      _Advice(w),
                      const SizedBox(height: AppSpace.section),
                      Semantics(header: true, child: Text('Nội dung bản tin', style: AppText.h3)),
                      const SizedBox(height: AppSpace.gap),
                      for (final p in w.body.split('\n'))
                        if (p.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
                            child: Text(p.trim(), style: AppText.bodyLg.copyWith(color: AppColors.ink)),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        MediaQuery.withClampedTextScaling(
          // Như thanh tab: ở cỡ chữ 200% thanh nút không được chiếm hết chỗ đọc bản tin.
          maxScaleFactor: AppSize.barTextScaleMax,
          child: Container(
            padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.cardGap, AppSpace.screen, AppSpace.cardGap),
            decoration: const BoxDecoration(
              color: AppColors.base100,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: AppButton(
                    label: 'Xem trên bản đồ',
                    icon: LucideIcons.map,
                    // shortcut: tab Bản đồ đọc tham số `lop` ở giai đoạn 7 để bật lớp thiên tai tương ứng.
                    onPressed: () => context.go(w.mapLayer == null ? '/ban-do' : '/ban-do?lop=${w.mapLayer}'),
                  ),
                ),
                const SizedBox(width: AppSpace.gap),
                Expanded(
                  flex: 2,
                  child: AppButton(
                    label: 'Chia sẻ',
                    icon: LucideIcons.share2,
                    variant: AppButtonVariant.outline,
                    onPressed: () => ref.read(shareTextProvider)(warningShareText(w), subject: w.title),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Dải cấp: nền cap-N-soft, viền trái màu cấp, nhãn cấp đặc, trạng thái, loại thiên tai.
/// Hết hiệu lực hoặc đã thu hồi: nền base-200, chữ muted.
class _LevelBand extends StatelessWidget {
  const _LevelBand(this.w);

  final Warning w;

  @override
  Widget build(BuildContext context) {
    final active = w.status == WarningStatus.active;
    final cap = w.level;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screen - AppSize.warningBorder,
          AppSpace.cardGap,
          AppSpace.screen,
          AppSpace.cardGap,
        ),
        decoration: BoxDecoration(
          color: active ? cap.soft : AppColors.base200,
          border: Border(
            left: BorderSide(color: active ? cap.solid : AppColors.line, width: AppSize.warningBorder),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpace.gap,
              runSpacing: AppSpace.gap,
              children: [
                if (active)
                  AppTag.cap(cap, solid: true)
                else
                  AppTag(
                    cap.label,
                    background: AppColors.base100,
                    foreground: AppColors.ink2,
                    border: true,
                    large: true,
                    strong: true,
                  ),
                AppTag(
                  w.status.label,
                  background: AppColors.base100,
                  foreground: active ? CapLevel.c0.ink : AppColors.ink2,
                  dot: active ? CapLevel.c0.solid : null,
                  border: true,
                  large: true,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.gap),
            Text(w.type, style: AppText.h3.copyWith(color: active ? cap.ink : AppColors.muted)),
            if (w.status == WarningStatus.revoked && w.revokedAt != null) ...[
              const SizedBox(height: AppSpace.xs),
              Text('Đã thu hồi lúc ${hhmmDdmm(w.revokedAt!)}', style: AppText.bodySm.copyWith(color: AppColors.muted)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Validity extends StatelessWidget {
  const _Validity(this.w);

  final Warning w;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: AppSpace.xs / 2),
          child: Icon(LucideIcons.clock, size: AppSize.icon, color: AppColors.ink2),
        ),
        const SizedBox(width: AppSpace.cardGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(validityText(w), style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
              Text(
                'Phát lúc ${hhmmDdmm(w.issuedAt)} · ${w.source}',
                style: AppText.bodySm.copyWith(color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Chip tên thôn; thôn của người dùng đứng đầu, tô nền cap-N-soft.
class _Areas extends StatelessWidget {
  const _Areas(this.w, {required this.myHamlet});

  final Warning w;
  final int? myHamlet;

  @override
  Widget build(BuildContext context) {
    final mine = w.areas.where((a) => a.id == myHamlet);
    final others = w.areas.where((a) => a.id != myHamlet);
    final active = w.status == WarningStatus.active;
    Widget chip(String text, {bool highlight = false}) => Container(
      constraints: const BoxConstraints(minHeight: AppSize.controlSm),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.cardGap, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: highlight ? w.level.soft : AppColors.base100,
        border: Border.all(color: highlight ? w.level.solid : AppColors.line),
        borderRadius: BorderRadius.circular(AppSize.controlSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (highlight) ...[
            Icon(LucideIcons.mapPin, size: AppSize.iconInButton - 2, color: w.level.ink),
            const SizedBox(width: AppSpace.xs),
          ],
          Flexible(
            child: Text(text, style: AppText.chip.copyWith(color: highlight ? w.level.ink : AppColors.ink)),
          ),
        ],
      ),
    );
    return Wrap(
      spacing: AppSpace.gap,
      runSpacing: AppSpace.gap,
      children: [
        for (final a in mine) chip('${a.name} - thôn của bạn', highlight: active),
        for (final a in others) chip(a.name),
      ],
    );
  }
}

/// Khuyến cáo: đầu thẻ tô theo cấp, mỗi dòng một bước có số thứ tự.
class _Advice extends StatelessWidget {
  const _Advice(this.w);

  final Warning w;

  @override
  Widget build(BuildContext context) {
    final active = w.status == WarningStatus.active;
    final steps = w.adviceSteps;
    final style = AppText.bodyLg.copyWith(color: AppColors.ink);
    final soft = active ? w.level.soft : AppColors.base200;
    final ink = active ? w.level.ink : AppColors.ink2;
    return AppCard(
      header: CardHeader(icon: LucideIcons.triangleAlert, title: 'Khuyến cáo', cap: active ? w.level : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (steps.length == 1)
            Text(steps.single, style: style)
          else
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpace.cardGap),
                child: MergeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: AppSize.stepNumber,
                        height: AppSize.stepNumber,
                        margin: const EdgeInsets.only(top: AppSpace.xs / 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
                        child: Text(
                          '${i + 1}',
                          style: AppText.bodySm.copyWith(color: ink, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: AppSpace.cardGap),
                      Expanded(child: Text(steps[i], style: style)),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
