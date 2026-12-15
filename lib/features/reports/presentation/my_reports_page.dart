import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/user_store.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/state_views.dart';
import '../data/report_repository.dart';
import '../domain/report.dart';
import 'report_widgets.dart';

/// Mục 10 và 12: phản ánh gửi từ máy này. Chờ gửi và chưa gửi được nằm trên, đã gửi nằm dưới.
class MyReportsPage extends ConsumerStatefulWidget {
  const MyReportsPage({super.key});

  @override
  ConsumerState<MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends ConsumerState<MyReportsPage> {
  final _code = TextEditingController();
  String? _codeError;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _lookup() {
    final code = normalizeReportCode(_code.text);
    setState(() => _codeError = code == null ? 'Mã phản ánh gồm 8 chữ và số, ví dụ K7P2QX9M.' : null);
    if (code != null) context.push('/them/phan-anh-cua-toi/$code');
  }

  Future<void> _refresh(ReportsState s) async {
    final reports = ref.read(reportsProvider.notifier);
    await Future.wait([
      reports.sendPending(),
      for (final r in s.sent) ref.read(reportLookupProvider(r.code).notifier).refresh(),
    ]);
  }

  Future<void> _edit(ReportForm f) async {
    final draft = await ref.read(userStoreProvider).read(UserKey.draft);
    final busy = draft is Map && draft['key'] != f.key && !ReportForm.fromJson(draft.cast()).isEmpty;
    if (busy && mounted) {
      final ok = await showAppSheet<bool>(
        context,
        title: 'Thay bản nháp đang có?',
        subtitle: 'Form đang có một bản nháp khác. Sửa phản ánh này thì bản nháp đó bị xoá.',
        builder: (context) => Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Để sau',
                variant: AppButtonVariant.outline,
                onPressed: () => Navigator.pop(context, false),
              ),
            ),
            const SizedBox(width: AppSpace.gap),
            Expanded(
              child: AppButton(label: 'Sửa phản ánh này', onPressed: () => Navigator.pop(context, true)),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await ref.read(reportsProvider.notifier).toDraft(f.key);
    if (mounted) context.go('/them/phan-anh');
  }

  Future<void> _remove(ReportForm f) async {
    final ok = await showAppSheet<bool>(
      context,
      title: 'Xoá phản ánh chưa gửi?',
      subtitle: '${reportTitle(f)}, lưu lúc ${hhmmDdmm(f.savedAt!)}. Nội dung và ảnh sẽ bị xoá khỏi máy.',
      builder: (context) => Row(
        children: [
          Expanded(
            child: AppButton(
              label: 'Giữ lại',
              variant: AppButtonVariant.outline,
              onPressed: () => Navigator.pop(context, false),
            ),
          ),
          const SizedBox(width: AppSpace.gap),
          Expanded(
            child: AppButton(
              label: 'Xoá',
              variant: AppButtonVariant.danger,
              onPressed: () => Navigator.pop(context, true),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(reportsProvider.notifier).remove(f.key);
  }

  @override
  Widget build(BuildContext context) {
    final reports = ref.watch(reportsProvider);
    final s = reports.value;
    final waiting = [...?s?.outbox.where((f) => f.error == null)];
    final failed = [...?s?.outbox.where((f) => f.error != null)];
    final sent = s?.sent ?? const <SentReport>[];
    final lookups = [for (final r in sent) ref.watch(reportLookupProvider(r.code)).value];
    final stale = [
      for (final l in lookups)
        if (l != null && l.offline) l.savedAt,
    ];

    return RefreshIndicator(
      onRefresh: () => s == null ? Future.value() : _refresh(s),
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.section),
        children: [
          if (stale.isNotEmpty) OfflineBanner(dataTime: stale.reduce((a, b) => a.isBefore(b) ? a : b)),
          const BackLink(label: 'Thêm', fallback: '/them'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(header: true, child: Text('Phản ánh của tôi', style: AppText.h1)),
                const SizedBox(height: AppSpace.xs),
                Text('Danh sách chỉ lưu trên máy này.', style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                const SizedBox(height: AppSpace.cardGap),
                _CodeLookup(controller: _code, error: _codeError, onSubmit: _lookup),
                const SizedBox(height: AppSpace.cardGap),
                if (s == null && reports.hasError)
                  ErrorRetry(
                    message: 'Không đọc được danh sách phản ánh trên máy.',
                    onRetry: () => ref.invalidate(reportsProvider),
                  )
                else if (s == null)
                  for (var i = 0; i < 3; i++) ...[
                    const SkeletonCard(height: AppSize.controlLg * 2),
                    const SizedBox(height: AppSpace.cardGap),
                  ]
                else if (s.outbox.isEmpty && sent.isEmpty)
                  EmptyState(
                    'Bạn chưa gửi phản ánh nào.',
                    icon: LucideIcons.clipboardList,
                    action: AppButton(
                      label: 'Gửi phản ánh',
                      icon: LucideIcons.megaphone,
                      onPressed: () => context.go('/them/phan-anh'),
                    ),
                  )
                else ...[
                  if (waiting.isNotEmpty) ...[
                    _GroupTitle('Đang chờ gửi (${waiting.length})'),
                    for (final f in waiting) ...[
                      _OutboxCard(
                        f,
                        sending: s.sending.contains(f.key),
                        onSend: () => ref.read(reportsProvider.notifier).send(f.key),
                        onRemove: () => _remove(f),
                      ),
                      const SizedBox(height: AppSpace.cardGap),
                    ],
                  ],
                  if (failed.isNotEmpty) ...[
                    _GroupTitle('Chưa gửi được (${failed.length})'),
                    for (final f in failed) ...[
                      _OutboxCard(f, sending: false, onEdit: () => _edit(f), onRemove: () => _remove(f)),
                      const SizedBox(height: AppSpace.cardGap),
                    ],
                  ],
                  if (sent.isNotEmpty) ...[
                    _GroupTitle('Đã gửi (${sent.length})'),
                    for (final r in sent) ...[_SentCard(r), const SizedBox(height: AppSpace.cardGap)],
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
    child: Semantics(header: true, child: Text(text, style: AppText.h3)),
  );
}

class _CodeLookup extends StatelessWidget {
  const _CodeLookup({required this.controller, required this.error, required this.onSubmit});

  final TextEditingController controller;
  final String? error;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
      borderSide: BorderSide(color: error == null ? AppColors.line : AppColors.error, width: error == null ? 1 : 2),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fieldLabel('Tra cứu mã khác'),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Semantics(
                label: 'Mã phản ánh cần tra',
                child: TextField(
                  controller: controller,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => onSubmit(),
                  style: AppText.body.copyWith(color: AppColors.ink),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.base100,
                    hintText: 'Mã 8 ký tự',
                    hintStyle: AppText.body.copyWith(color: AppColors.muted),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    constraints: const BoxConstraints(minHeight: AppSize.control),
                    enabledBorder: border,
                    focusedBorder: border.copyWith(
                      borderSide: BorderSide(color: error == null ? AppColors.primary : AppColors.error, width: 2),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.gap),
            AppButton(label: 'Tra cứu', variant: AppButtonVariant.outline, onPressed: onSubmit),
          ],
        ),
        if (error != null) FieldError(error!),
      ],
    );
  }
}

/// Thẻ phản ánh trong hàng chờ: nền cap-1-soft khi chờ gửi, cap-3-soft khi máy chủ từ chối.
class _OutboxCard extends StatelessWidget {
  const _OutboxCard(this.f, {required this.sending, this.onSend, this.onEdit, required this.onRemove});

  final ReportForm f;
  final bool sending;
  final VoidCallback? onSend;
  final VoidCallback? onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final failed = f.error != null;
    final cap = failed ? CapLevel.c3 : CapLevel.c1;
    final photos = f.photos.isEmpty ? '' : ' · ${f.photos.length} ảnh';
    return Container(
      padding: const EdgeInsets.all(AppSpace.card),
      decoration: BoxDecoration(
        color: cap.soft,
        border: Border.all(color: cap.solid.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(failed ? LucideIcons.circleAlert : LucideIcons.wifiOff, size: AppSize.icon, color: cap.ink),
              const SizedBox(width: AppSpace.gap),
              Expanded(child: Text(reportTitle(f), style: AppText.h3)),
            ],
          ),
          const SizedBox(height: AppSpace.gap),
          Text(
            failed
                ? 'Lưu lúc ${hhmmDdmm(f.savedAt!)}$photos'
                : 'Lưu lúc ${hhmmDdmm(f.savedAt!)}$photos. App sẽ tự gửi khi có mạng.',
            style: AppText.bodySm.copyWith(color: AppColors.ink2),
          ),
          if (failed) FieldError(f.errorText!),
          const SizedBox(height: AppSpace.cardGap),
          Wrap(
            spacing: AppSpace.gap,
            runSpacing: AppSpace.gap,
            children: [
              if (onSend != null)
                AppButton(label: 'Gửi ngay', size: AppButtonSize.small, loading: sending, onPressed: onSend),
              if (onEdit != null)
                AppButton(label: 'Sửa', icon: LucideIcons.pencil, size: AppButtonSize.small, onPressed: onEdit),
              AppButton(
                label: 'Xoá',
                icon: LucideIcons.trash2,
                variant: AppButtonVariant.danger,
                size: AppButtonSize.small,
                onPressed: sending ? null : onRemove,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Thẻ phản ánh đã gửi: mã, loại và ngày gửi, nhãn trạng thái lấy từ máy chủ.
class _SentCard extends ConsumerWidget {
  const _SentCard(this.r);

  final SentReport r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lookup = ref.watch(reportLookupProvider(r.code));
    final l = lookup.value?.data;
    final type = l?.type?.name ?? r.type?.name;
    final sentAt = l?.sentAt ?? r.sentAt;
    final line = [?type, if (sentAt != null) ddmm(sentAt)].join(' · ');
    return Pressable(
      onPressed: () => context.push('/them/phan-anh-cua-toi/${r.code}'),
      radius: AppRadius.card,
      semanticLabel: 'Phản ánh ${r.code}, $line${l == null ? '' : ', ${l.status.label}'}',
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.cardGap),
        decoration: BoxDecoration(
          color: pressed ? AppColors.cham50 : AppColors.base100,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.code, style: AppText.reportCodeSm),
                  const SizedBox(height: 2),
                  Text(line, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.gap),
            if (l != null)
              ReportStatusTag(l.status)
            else if (lookup.isLoading)
              const SkeletonBox(width: AppSize.newsThumb, height: AppSize.skeletonTitle + AppSpace.gap),
          ],
        ),
      ),
    );
  }
}
