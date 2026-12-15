import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_tag.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/news.dart';

/// Thẻ tin như web: ảnh 96 × 96 bên trái, nhãn chuyên mục, tiêu đề tối đa 3 dòng, giờ đăng và lượt xem.
class NewsCard extends StatelessWidget {
  const NewsCard({super.key, required this.item, required this.onPressed, this.saved = false});

  final NewsItem item;
  final VoidCallback onPressed;

  /// Bài đã mở, đọc được khi mất mạng: nhãn "Đã lưu" (cẩm nang).
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final meta = item.publishedAt == null ? null : hhmmDdmm(item.publishedAt!);
    final tags = [?item.category?.name, if (item.isNew) 'mới', if (saved) 'đã lưu'];
    return Pressable(
      onPressed: onPressed,
      radius: AppRadius.card,
      semanticLabel: [if (tags.isNotEmpty) tags.join(', '), item.title, ?meta].join('. '),
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.all(AppSpace.cardGap),
        decoration: BoxDecoration(
          color: pressed ? AppColors.cham50 : AppColors.base100,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Thumb(item.thumb),
            const SizedBox(width: AppSpace.cardGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (tags.isNotEmpty) ...[
                    Wrap(
                      spacing: AppSpace.xs,
                      runSpacing: AppSpace.xs,
                      children: [
                        if (item.category case final c?) AppTag.sub(c.name),
                        if (item.isNew) const AppTag.isNew(),
                        if (saved) const AppTag.saved(),
                      ],
                    ),
                    const SizedBox(height: AppSpace.xs),
                  ],
                  Text(item.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.h3),
                  if (meta != null) ...[
                    const SizedBox(height: AppSpace.xs),
                    Text(meta, style: AppText.caption.copyWith(color: AppColors.muted)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.url);

  final String? url;

  @override
  Widget build(BuildContext context) {
    const empty = Center(
      child: Icon(LucideIcons.image, size: AppSize.iconInBox, color: AppColors.muted),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Container(
        width: AppSize.newsThumb,
        height: AppSize.newsThumb,
        color: AppColors.cham50,
        child: url == null
            ? empty
            : Image.network(
                url!,
                fit: BoxFit.cover,
                cacheWidth: (AppSize.newsThumb * MediaQuery.devicePixelRatioOf(context)).round(), // đỡ tốn RAM
                errorBuilder: (_, _, _) => empty,
              ),
      ),
    );
  }
}

/// Khung xương của thẻ tin: ô ảnh và ba vạch chữ, đúng hình thẻ.
class NewsCardSkeleton extends StatelessWidget {
  const NewsCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      padding: const EdgeInsets.all(AppSpace.cardGap),
      decoration: BoxDecoration(
        color: AppColors.base100,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: AppSize.newsThumb, height: AppSize.newsThumb, radius: AppRadius.control),
          SizedBox(width: AppSpace.cardGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(widthFactor: 0.35, child: SkeletonBox(height: AppSize.skeletonTitle)),
                SizedBox(height: AppSpace.cardGap),
                SkeletonBox(height: AppSize.skeletonTitle),
                SizedBox(height: AppSpace.gap),
                FractionallySizedBox(widthFactor: 0.75, child: SkeletonBox(height: AppSize.skeletonTitle)),
                SizedBox(height: AppSpace.gap),
                FractionallySizedBox(widthFactor: 0.45, child: SkeletonBox(height: AppSize.skeletonLine)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
