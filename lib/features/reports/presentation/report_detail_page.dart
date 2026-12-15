import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/json_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/state_views.dart';
import '../data/report_repository.dart';
import '../domain/report.dart';
import 'report_result_page.dart';
import 'report_widgets.dart';

/// Mục 10: chi tiết một phản ánh. Nội dung và ảnh chỉ có khi gửi từ máy này (API tra mã không trả).
class ReportDetailPage extends ConsumerWidget {
  const ReportDetailPage({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lookup = ref.watch(reportLookupProvider(code));
    final local = ref.watch(reportsProvider).value?.sent.where((r) => r.code == code).firstOrNull;
    final l = lookup.value?.data;
    final error = lookup.error;

    final Widget body;
    if (l != null) {
      body = _Detail(code: code, report: l, local: local);
    } else if (error is ApiException && error.kind == ApiErrorKind.notFound) {
      body = EmptyState('Không tìm thấy phản ánh có mã $code. Kiểm tra lại mã rồi tra lại.', icon: LucideIcons.searchX);
    } else if (error != null) {
      body = ErrorRetry(
        message: error is ApiException && error.kind == ApiErrorKind.rateLimited
            ? 'Bạn vừa tra nhiều lần. Thử lại sau ít phút.'
            : 'Chưa tải được trạng thái phản ánh. Kiểm tra kết nối mạng.',
        onRetry: () => ref.invalidate(reportLookupProvider(code)),
      );
    } else {
      body = const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SkeletonBox(width: AppSize.newsThumb * 2, height: AppSize.controlLg),
          SizedBox(height: AppSpace.card),
          SkeletonCard(height: AppSize.newsThumb * 2),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(reportLookupProvider(code).notifier).refresh(),
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.section),
        children: [
          if (lookup.value?.offline ?? false) OfflineBanner(dataTime: lookup.value!.savedAt),
          const BackLink(label: 'Phản ánh của tôi', fallback: '/them/phan-anh-cua-toi'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
            child: body,
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.code, required this.report, required this.local});

  final String code;
  final ReportLookup report;
  final SentReport? local;

  @override
  Widget build(BuildContext context) {
    final text = local?.text;
    final type = report.type ?? local?.type;
    final sentAt = report.sentAt ?? local?.sentAt;
    final place = report.place ?? local?.place;
    final thumbs = local?.thumbs ?? const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Mã phản ánh', style: AppText.bodySm.copyWith(color: AppColors.muted)),
        Row(
          children: [
            Flexible(
              child: Semantics(
                label: 'Mã ${code.split('').join(' ')}',
                excludeSemantics: true,
                // Chữ to 200%: mã thu nhỏ cho vừa một dòng, không ngắt giữa mã.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(code, style: AppText.reportCodeMd, maxLines: 1, softWrap: false),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            AppButton(
              icon: LucideIcons.copy,
              semanticLabel: 'Sao chép mã',
              variant: AppButtonVariant.text,
              onPressed: () => copyReportCode(context, code),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        Wrap(
          spacing: AppSpace.gap,
          runSpacing: AppSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ReportStatusTag(report.status),
            if ([?type?.name, if (sentAt != null) 'gửi ${hhmmDdmm(sentAt)}'] case final line when line.isNotEmpty)
              Text(line.join(' · '), style: AppText.bodySm.copyWith(color: AppColors.ink2)),
          ],
        ),
        const SizedBox(height: AppSpace.card),
        _Card(child: _Timeline(report)),
        if (report.reply != null) ...[
          const SizedBox(height: AppSpace.cardGap),
          _Card(
            color: AppColors.la50,
            borderColor: AppColors.la300,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.messageCircle, size: AppSize.icon, color: AppColors.la700),
                    const SizedBox(width: AppSpace.gap),
                    Semantics(header: true, child: Text('Trả lời của xã', style: AppText.h3)),
                  ],
                ),
                const SizedBox(height: AppSpace.gap),
                Text(report.reply!, style: AppText.body),
                if (report.updatedAt != null) ...[
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    'Cập nhật ${hhmmDdmm(report.updatedAt!)}',
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (text != null || place != null || thumbs.isNotEmpty) ...[
          const SizedBox(height: AppSpace.cardGap),
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text('Nội dung đã gửi', style: AppText.h3)),
                if (text != null && text.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.gap),
                  Text(text, style: AppText.body),
                ],
                if (place != null) ...[
                  const SizedBox(height: AppSpace.gap),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(LucideIcons.mapPin, size: AppSize.chipIcon, color: AppColors.ink2),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(place, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                      ),
                    ],
                  ),
                ],
                // Mở bằng "Tra cứu mã khác" hoặc sau khi cài lại app: không có ảnh, bỏ hẳn khối ảnh.
                if (thumbs.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.cardGap),
                  Wrap(
                    spacing: AppSpace.gap,
                    runSpacing: AppSpace.gap,
                    children: [for (final t in thumbs) ReportPhoto(t, size: AppSize.newsThumb)],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.color = AppColors.base100, this.borderColor = AppColors.line});

  final Widget child;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.card),
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: borderColor),
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: child,
  );
}

/// Mốc dọc: Đã tiếp nhận, Đang xử lý, Đã xử lý. Máy chủ chỉ lưu giờ gửi và giờ cập nhật cuối, nên mốc ở giữa đã qua
/// chỉ có tên. "Không xử lý" chỉ có 2 mốc: máy chủ không cho biết phản ánh có qua bước đang xử lý hay không.
class _Timeline extends StatelessWidget {
  const _Timeline(this.r);

  final ReportLookup r;

  @override
  Widget build(BuildContext context) {
    final steps = r.status == ReportStatus.declined
        ? [ReportStatus.received, ReportStatus.declined]
        : [ReportStatus.received, ReportStatus.processing, ReportStatus.done];
    final current = steps.indexOf(r.status);
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          _Step(
            status: steps[i],
            state: i < current ? _StepState.past : (i == current ? _StepState.current : _StepState.future),
            time: i == 0 ? r.sentAt : (i == current ? r.updatedAt : null),
            last: i == steps.length - 1,
          ),
      ],
    );
  }
}

enum _StepState { past, current, future }

class _Step extends StatelessWidget {
  const _Step({required this.status, required this.state, required this.time, required this.last});

  final ReportStatus status;
  final _StepState state;
  final DateTime? time;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final done = state != _StepState.future;
    final (color, icon) = switch (status) {
      _ when !done => (AppColors.line, null),
      ReportStatus.done when state == _StepState.current => (AppColors.success, LucideIcons.check),
      ReportStatus.declined => (AppColors.muted, LucideIcons.x),
      _ => (AppColors.primary, LucideIcons.check),
    };
    return Semantics(
      label: '${status.label}${time == null ? '' : ', ${hhmmDdmm(time!)}'}${done ? '' : ', chưa tới'}',
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                Container(
                  width: AppSize.timelineDot,
                  height: AppSize.timelineDot,
                  decoration: BoxDecoration(
                    color: done ? color : AppColors.base100,
                    shape: BoxShape.circle,
                    border: done ? null : Border.all(color: color, width: AppSize.timelineLine),
                  ),
                  child: icon == null ? null : Icon(icon, size: AppSize.chipIcon, color: AppColors.base100),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: AppSize.timelineLine,
                      color: state == _StepState.past ? AppColors.primary : AppColors.line,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: AppSpace.cardGap),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : AppSize.timelineGap),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status.label,
                      style: AppText.body.copyWith(
                        color: done ? AppColors.ink : AppColors.muted,
                        fontWeight: state == _StepState.current ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    if (time != null) Text(hhmmDdmm(time!), style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
