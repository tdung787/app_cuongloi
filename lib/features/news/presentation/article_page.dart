import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/json_api.dart';
import '../../../core/platform/share.dart';
import '../../../core/platform/speech.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/app_tag.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/state_views.dart';
import '../data/article_settings.dart';
import '../data/news_repository.dart';
import '../domain/news.dart';

/// Đường dẫn bài trên web để chia sẻ. shortcut: đoán theo đường dẫn API; đổi khi máy chủ trả `url` của bài.
/// Dự phòng khi máy chủ không gửi `url`.
Uri articleWebUrl(String slug) => Uri.parse('$apiBase/tin-tuc/$slug');

Future<void> _open(BuildContext context, Uri url) async {
  final ok = await launchUrl(url, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) showAppSnackBar(context, 'Không mở được. Thử lại sau.');
}

/// Chi tiết tin (mục 4): ảnh đầu, tiêu đề h1, ngày đăng, nội dung body-lg, tệp đính kèm,
/// thanh dưới gồm Chia sẻ, Cỡ chữ, Nghe bài. Cũng dùng cho bài cẩm nang.
class ArticlePage extends ConsumerStatefulWidget {
  const ArticlePage({super.key, required this.slug, required this.backLabel, required this.backPath});

  final String slug;
  final String backLabel;
  final String backPath;

  @override
  ConsumerState<ArticlePage> createState() => _ArticlePageState();
}

class _ArticlePageState extends ConsumerState<ArticlePage> {
  bool _speaking = false;
  late final Speaker _speaker = ref.read(speakerProvider);

  @override
  void dispose() {
    if (_speaking) _speaker.stop();
    super.dispose();
  }

  Future<void> _toggleSpeech(NewsArticle a) async {
    if (_speaking) {
      setState(() => _speaking = false);
      await _speaker.stop();
      return;
    }
    setState(() => _speaking = true);
    final ok = await _speaker.speak([a.info.title, ...a.paragraphs]);
    if (!mounted) return;
    setState(() => _speaking = false);
    if (!ok) {
      showAppSnackBar(context, 'Máy chưa có giọng đọc tiếng Việt. Cài trong phần Chuyển văn bản thành giọng nói.');
    }
  }

  void _chooseScale(double current) {
    showAppSheet<void>(
      context,
      title: 'Cỡ chữ của bài',
      builder: (sheet) => Column(
        children: [
          for (final (scale, label) in articleScales)
            Pressable(
              onPressed: () {
                ref.read(articleScaleProvider.notifier).select(scale);
                Navigator.pop(sheet);
              },
              selected: scale == current,
              semanticLabel: label,
              builder: (context, pressed) => Container(
                color: pressed ? AppColors.cham50 : null,
                padding: const EdgeInsets.symmetric(vertical: AppSpace.cardGap),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(label, style: AppText.body.copyWith(fontSize: AppText.body.fontSize! * scale)),
                    ),
                    if (scale == current) const Icon(LucideIcons.check, size: AppSize.icon, color: AppColors.primary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final article = ref.watch(newsArticleProvider(widget.slug));
    final scale = ref.watch(articleScaleProvider).value ?? articleScales.first.$1;
    final a = article.value?.data;

    final back = BackLink(label: widget.backLabel, fallback: widget.backPath);
    if (a == null) {
      return ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.section),
        children: [
          back,
          Padding(
            padding: const EdgeInsets.all(AppSpace.screen),
            child: article.hasError
                ? ErrorRetry(onRetry: () => ref.read(newsArticleProvider(widget.slug).notifier).refresh())
                : const _ArticleSkeleton(),
          ),
        ],
      );
    }

    final bodyStyle = AppText.bodyLg.copyWith(color: AppColors.ink, fontSize: AppText.bodyLg.fontSize! * scale);
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.read(newsArticleProvider(widget.slug).notifier).refresh(),
            color: AppColors.primary,
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpace.section),
              children: [
                if (article.value!.offline) OfflineBanner(dataTime: article.value!.savedAt),
                back,
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.screen, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Cover(a.info.image),
                      const SizedBox(height: AppSpace.card),
                      AppTag.sub(a.info.category.name),
                      const SizedBox(height: AppSpace.gap),
                      Semantics(header: true, child: Text(a.info.title, style: AppText.h1)),
                      const SizedBox(height: AppSpace.gap),
                      Text(
                        'Đăng ${hhmm(a.info.publishedAt)}, ${ddmmyyyy(a.info.publishedAt)}',
                        style: AppText.bodySm.copyWith(color: AppColors.muted),
                      ),
                      const SizedBox(height: AppSpace.card),
                      // Đoạn văn thuần (`doan_van`), theo cỡ chữ đã chọn của bài.
                      for (final p in a.paragraphs)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
                          child: Text(p, style: bodyStyle),
                        ),
                      if (a.source != null)
                        Text('Nguồn: ${a.source}', style: AppText.bodySm.copyWith(color: AppColors.muted)),
                      if (a.attachments.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.section),
                        Semantics(header: true, child: Text('Tệp đính kèm', style: AppText.h3)),
                        const SizedBox(height: AppSpace.gap),
                        for (final f in a.attachments) ...[
                          _AttachmentTile(f, onPressed: () => _open(context, f.url)),
                          const SizedBox(height: AppSpace.gap),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _BottomBar(
          children: [
            AppButton(
              label: 'Chia sẻ',
              icon: LucideIcons.share2,
              variant: AppButtonVariant.text,
              onPressed: () => ref.read(shareTextProvider)(
                '${a.info.title}\n${a.info.webUrl ?? articleWebUrl(a.info.slug)}',
                subject: a.info.title,
              ),
            ),
            AppButton(
              label: 'Cỡ chữ',
              icon: LucideIcons.type,
              variant: AppButtonVariant.text,
              onPressed: () => _chooseScale(scale),
            ),
            AppButton(
              label: _speaking ? 'Dừng đọc' : 'Nghe bài',
              icon: _speaking ? LucideIcons.square : LucideIcons.volume2,
              variant: AppButtonVariant.text,
              onPressed: () => _toggleSpeech(a),
            ),
          ],
        ),
      ],
    );
  }
}

/// Thanh nút cố định ở đáy màn con, nằm trên thanh tab.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    // Như thanh tab: ở cỡ chữ 200% thanh nút không được chiếm hết chỗ đọc bài.
    maxScaleFactor: AppSize.barTextScaleMax,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.gap, vertical: AppSpace.xs),
      decoration: const BoxDecoration(
        color: AppColors.base100,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(children: [for (final c in children) Expanded(child: c)]),
    ),
  );
}

class _Cover extends StatelessWidget {
  const _Cover(this.url);

  final String? url;

  @override
  Widget build(BuildContext context) {
    const empty = Center(
      child: Icon(LucideIcons.image, size: AppSize.iconBox, color: AppColors.muted),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        height: AppSize.articleCover,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.cham50,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: url == null
            ? empty
            : LayoutBuilder(
                builder: (context, c) => Image.network(
                  url!,
                  fit: BoxFit.cover,
                  cacheWidth: (c.maxWidth * MediaQuery.devicePixelRatioOf(context)).round(),
                  errorBuilder: (_, _, _) => empty,
                ),
              ),
      ),
    );
  }
}

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile(this.file, {required this.onPressed});

  final Attachment file;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final detail = [
      file.type,
      if (file.sizeBytes != null) fmtBytes(file.sizeBytes!),
      'mở bằng trình xem của máy',
    ].join(' · ');
    return Pressable(
      onPressed: onPressed,
      radius: AppRadius.card,
      semanticLabel: 'Tệp ${file.name}, $detail',
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.all(AppSpace.cardGap),
        decoration: BoxDecoration(
          color: pressed ? AppColors.cham50 : AppColors.base100,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          children: [
            Container(
              width: AppSize.iconBox,
              height: AppSize.iconBox,
              decoration: BoxDecoration(color: AppColors.cham50, borderRadius: BorderRadius.circular(AppRadius.badge)),
              child: const Icon(LucideIcons.fileText, size: AppSize.icon, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpace.cardGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(file.name, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                  Text(detail, style: AppText.caption.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            const Icon(LucideIcons.chevronRight, size: AppSize.icon, color: AppColors.ink2),
          ],
        ),
      ),
    );
  }
}

class _ArticleSkeleton extends StatelessWidget {
  const _ArticleSkeleton();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonBox(height: AppSize.articleCover, radius: AppRadius.card, color: AppColors.base100),
        SizedBox(height: AppSpace.card),
        FractionallySizedBox(
          widthFactor: 0.25,
          child: SkeletonBox(height: AppSize.skeletonTitle, color: AppColors.base100),
        ),
        SizedBox(height: AppSpace.cardGap),
        SkeletonBox(height: AppSize.skeletonTitle * 2, color: AppColors.base100),
        SizedBox(height: AppSpace.gap),
        FractionallySizedBox(
          widthFactor: 0.7,
          child: SkeletonBox(height: AppSize.skeletonTitle * 2, color: AppColors.base100),
        ),
        SizedBox(height: AppSpace.section),
        SkeletonBox(height: AppSize.skeletonLine, color: AppColors.base100),
        SizedBox(height: AppSpace.gap),
        SkeletonBox(height: AppSize.skeletonLine, color: AppColors.base100),
        SizedBox(height: AppSpace.gap),
        FractionallySizedBox(
          widthFactor: 0.6,
          child: SkeletonBox(height: AppSize.skeletonLine, color: AppColors.base100),
        ),
      ],
    ),
  );
}
