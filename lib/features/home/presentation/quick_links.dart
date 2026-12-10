import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/pressable.dart';
import '../domain/home_data.dart';

/// Liên kết nhanh: thẻ vuốt ngang, mở bằng trình duyệt.
class QuickLinks extends StatelessWidget {
  const QuickLinks({super.key, required this.links});

  final List<QuickLink> links;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final l in links) ...[
              SizedBox(width: MediaQuery.textScalerOf(context).scale(AppSize.quickLink), child: _LinkCard(l)),
              const SizedBox(width: AppSpace.cardGap),
            ],
          ],
        ),
      ),
    );
  }
}

class _LinkCard extends StatelessWidget {
  const _LinkCard(this.link);

  final QuickLink link;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: () => launchUrl(link.url, mode: LaunchMode.externalApplication),
      radius: AppRadius.card,
      semanticLabel: '${link.name}, ${link.description}. Mở trang web',
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.all(AppSpace.cardGap),
        decoration: BoxDecoration(
          color: pressed ? AppColors.cham50 : AppColors.base100,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(link.name, style: AppText.h3)),
                const Icon(LucideIcons.externalLink, size: AppSize.icon, color: AppColors.primary),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              link.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.bodySm.copyWith(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
