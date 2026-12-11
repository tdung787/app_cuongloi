import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/data/cached_loader.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/state_views.dart';
import '../data/media_repository.dart';
import '../domain/media.dart';
import 'media_widgets.dart';

/// Mở video YouTube: ứng dụng YouTube nếu máy có, không thì trình duyệt.
Future<bool> openYoutube(String id) =>
    launchUrl(Uri.https('www.youtube.com', '/watch', {'v': id}), mode: LaunchMode.externalApplication);

/// Ảnh và video (mục 14, ảnh 33 và 35): hai thẻ Ảnh, Video.
class MediaPage extends ConsumerStatefulWidget {
  const MediaPage({super.key, this.videos = false});

  /// Mở sẵn thẻ Video (dòng "Video" của tab Thêm).
  final bool videos;

  @override
  ConsumerState<MediaPage> createState() => _MediaPageState();
}

class _MediaPageState extends ConsumerState<MediaPage> {
  late int _tab = widget.videos ? 1 : 0;

  @override
  Widget build(BuildContext context) {
    final albums = _tab == 0 ? ref.watch(albumsProvider) : null;
    final videos = _tab == 1 ? ref.watch(videosProvider) : null;
    final AsyncValue<Cached<List<Object>>> current = albums ?? videos!;
    final data = current.value;

    Future<void> refresh() =>
        _tab == 0 ? ref.read(albumsProvider.notifier).refresh() : ref.read(videosProvider.notifier).refresh();

    Widget body;
    if (data != null) {
      if (data.data.isEmpty) {
        body = EmptyState(
          _tab == 0 ? 'Chưa có album ảnh nào.' : 'Chưa có video nào.',
          icon: _tab == 0 ? LucideIcons.images : LucideIcons.video,
        );
      } else if (_tab == 0) {
        body = _AlbumGrid(albums: albums!.value!.data);
      } else {
        body = Column(
          children: [
            for (final v in videos!.value!.data)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
                child: _VideoCard(video: v),
              ),
          ],
        );
      }
    } else if (current.hasError) {
      body = ErrorRetry(onRetry: refresh);
    } else {
      body = _tab == 0 ? const _AlbumGridSkeleton() : const _VideoSkeleton();
    }

    return RefreshIndicator(
      onRefresh: refresh,
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.section),
        children: [
          if (data?.offline ?? false)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.gap, AppSpace.screen, 0),
              child: OfflineBanner(dataTime: data!.savedAt),
            ),
          const BackLink(label: 'Thêm', fallback: '/them'),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.gap, AppSpace.screen, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(header: true, child: Text('Ảnh và video', style: AppText.h1)),
                const SizedBox(height: AppSpace.cardGap),
                AppSegmented(
                  options: const ['Ảnh', 'Video'],
                  selected: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
                const SizedBox(height: AppSpace.cardGap),
                body,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lưới 2 cột: ảnh bìa vuông, tên 2 dòng, số ảnh. Dựng theo hàng để chữ to thì hàng cao lên theo chữ.
class _AlbumGrid extends StatelessWidget {
  const _AlbumGrid({required this.albums});

  final List<Album> albums;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < albums.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.card),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _AlbumTile(album: albums[i])),
              const SizedBox(width: AppSpace.cardGap),
              Expanded(child: i + 1 < albums.length ? _AlbumTile(album: albums[i + 1]) : const SizedBox()),
            ],
          ),
        ),
    ],
  );
}

class _AlbumTile extends StatelessWidget {
  const _AlbumTile({required this.album});

  final Album album;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: () => context.go('/them/anh-video/${album.slug}'),
    semanticLabel: '${album.title}, ${album.count} ảnh',
    radius: AppRadius.card,
    builder: (context, pressed) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: NetImage(album.cover, dim: pressed),
          ),
        ),
        const SizedBox(height: AppSpace.gap),
        Text(
          album.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: AppSpace.xs),
        Text('${album.count} ảnh', style: AppText.bodySm.copyWith(color: AppColors.ink2)),
      ],
    ),
  );
}

/// Thẻ video: ảnh bìa YouTube 16:9 có nút phát, tiêu đề, ngày.
class _VideoCard extends StatelessWidget {
  const _VideoCard({required this.video});

  final Video video;

  Future<void> _open(BuildContext context) async {
    final ok = await openYoutube(video.youtubeId).catchError((_) => false);
    if (!ok && context.mounted) showAppSnackBar(context, 'Không mở được video. Kiểm tra kết nối mạng.');
  }

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: () => _open(context),
    semanticLabel: 'Xem video ${video.title}, ${ddmmyyyy(video.date)}',
    radius: AppRadius.card,
    builder: (context, pressed) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: pressed ? AppColors.cham50 : AppColors.base100,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                NetImage(video.thumbnail, showIcon: false),
                Center(
                  child: Container(
                    width: AppSize.playButton,
                    height: AppSize.playButton,
                    decoration: const BoxDecoration(color: AppColors.cham950, shape: BoxShape.circle),
                    child: const Icon(LucideIcons.play, size: AppSize.iconInBox, color: AppColors.base100),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(video.title, style: AppText.h3),
                const SizedBox(height: AppSpace.xs),
                Text('${ddmmyyyy(video.date)} · YouTube', style: AppText.caption.copyWith(color: AppColors.ink2)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Khung xương lưới 2 cột, đúng hình ô album: ảnh bìa vuông viền line, tên, số ảnh.
/// Nền màn là base-200 nên khối xương dùng base-100 (base-200 sẽ lẫn vào nền).
class _AlbumGridSkeleton extends StatelessWidget {
  const _AlbumGridSkeleton();

  @override
  Widget build(BuildContext context) {
    final tile = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.base100,
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.gap),
        const SkeletonBox(height: AppSize.skeletonTitle, color: AppColors.base100),
        const SizedBox(height: AppSpace.gap),
        const FractionallySizedBox(
          widthFactor: 0.4,
          child: SkeletonBox(height: AppSize.skeletonLine, color: AppColors.base100),
        ),
      ],
    );
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.card),
              child: Row(
                children: [
                  Expanded(child: tile),
                  const SizedBox(width: AppSpace.cardGap),
                  Expanded(child: tile),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Khung xương thẻ video: thẻ trắng, khối ảnh bìa 16:9 base-200, vạch tiêu đề và ngày.
class _VideoSkeleton extends StatelessWidget {
  const _VideoSkeleton();

  @override
  Widget build(BuildContext context) {
    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.base100,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: SkeletonBox(height: double.infinity, radius: 0),
          ),
          Padding(
            padding: EdgeInsets.all(AppSpace.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(widthFactor: 0.8, child: SkeletonBox(height: AppSize.skeletonTitle)),
                SizedBox(height: AppSpace.gap),
                FractionallySizedBox(widthFactor: 0.35, child: SkeletonBox(height: AppSize.skeletonLine)),
              ],
            ),
          ),
        ],
      ),
    );
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
              child: card,
            ),
        ],
      ),
    );
  }
}
