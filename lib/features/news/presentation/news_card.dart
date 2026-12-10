import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_tag.dart';
import '../../../core/widgets/pressable.dart';
import '../domain/news.dart';

/// Thẻ tin như web: ảnh 96 × 96 bên trái, nhãn chuyên mục, tiêu đề tối đa 3 dòng, giờ đăng và lượt xem.
class NewsCard extends StatelessWidget {
  const NewsCard({super.key, required this.item, required this.onPressed});

  final NewsItem item;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final meta = '${hhmmDdmm(item.publishedAt)} · ${item.views} lượt xem';
    return Pressable(
      onPressed: onPressed,
      radius: AppRadius.card,
      semanticLabel: '${item.category.name}${item.isNew ? ', mới' : ''}. ${item.title}. $meta',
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
            _Thumb(item.cover),
            const SizedBox(width: AppSpace.cardGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xs,
                    children: [AppTag.sub(item.category.name), if (item.isNew) const AppTag.isNew()],
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(item.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.h3),
                  const SizedBox(height: AppSpace.xs),
                  Text(meta, style: AppText.caption.copyWith(color: AppColors.muted)),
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
