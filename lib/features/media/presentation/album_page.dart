import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/state_views.dart';
import '../../permissions/permission_page.dart';
import '../data/media_repository.dart';
import '../domain/media.dart';
import 'media_widgets.dart';

/// Trong album (ảnh 34): lưới 3 cột sát mép, khoảng cách 2. Chạm ảnh thì xem toàn màn hình.
class AlbumPage extends ConsumerWidget {
  const AlbumPage({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(albumProvider(slug));
    final data = detail.value;
    Future<void> refresh() => ref.read(albumProvider(slug).notifier).refresh();

    final head = <Widget>[
      if (data?.offline ?? false)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.gap, AppSpace.screen, 0),
          child: OfflineBanner(dataTime: data!.savedAt),
        ),
      const BackLink(label: 'Ảnh và video', fallback: '/them/anh-video'),
    ];

    if (data == null) {
      return ListView(
        children: [
          ...head,
          if (detail.hasError)
            ErrorRetry(onRetry: refresh)
          else
            const Padding(
              padding: EdgeInsets.all(AppSpace.screen),
              child: ExcludeSemantics(
                child: SkeletonBox(height: AppSize.skeletonTitle * 2, color: AppColors.base100),
              ),
            ),
        ],
      );
    }

    final album = data.data.album;
    final photos = data.data.photos;
    return RefreshIndicator(
      onRefresh: refresh,
      color: AppColors.primary,
      child: CustomScrollView(
        slivers: [
          SliverList.list(
            children: [
              ...head,
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.gap, AppSpace.screen, AppSpace.card),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(header: true, child: Text(album.title, style: AppText.h2)),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      [
                        '${album.count ?? photos.length} ảnh',
                        if (album.date case final d?) 'đăng ${ddmmyyyy(d)}',
                      ].join(' · '),
                      style: AppText.bodySm.copyWith(color: AppColors.ink2),
                    ),
                  ],
                ),
              ),
              if (photos.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpace.screen),
                  child: EmptyState('Album này chưa có ảnh.', icon: LucideIcons.image),
                ),
            ],
          ),
          SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: AppSize.albumGap,
              crossAxisSpacing: AppSize.albumGap,
            ),
            itemCount: photos.length,
            itemBuilder: (context, i) => Pressable(
              onPressed: () => showPhotoViewer(photos, i),
              radius: 0,
              semanticLabel: 'Ảnh ${i + 1} trên ${photos.length}, xem toàn màn hình',
              builder: (context, pressed) => NetImage(photos[i].thumb, dim: pressed),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppSpace.section)),
        ],
      ),
    );
  }
}

/// Xem ảnh toàn màn hình, phủ cả thanh tab.
Future<void> showPhotoViewer(List<Photo> photos, int index) async {
  await rootNavigatorKey.currentState?.push(
    MaterialPageRoute<void>(
      builder: (_) => PhotoViewer(photos: photos, initial: index),
    ),
  );
}

/// Nền cham-950, vuốt ngang để chuyển ảnh, chụm ngón để phóng. Được xoay ngang khi đang xem.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({super.key, required this.photos, required this.initial});

  final List<Photo> photos;
  final int initial;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.photos.length;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.cham950,
        body: Stack(
          children: [
            PageView.builder(
              controller: _pages,
              itemCount: n,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) => InteractiveViewer(
                maxScale: 4,
                child: Center(
                  child: Image.network(
                    widget.photos[i].full,
                    fit: BoxFit.contain,
                    semanticLabel: 'Ảnh ${i + 1} trên $n',
                    // Biết cỡ ảnh (`rong`, `cao`) thì giữ đúng khung trong lúc tải, ảnh hiện ra không làm nhảy bố cục.
                    loadingBuilder: (_, child, progress) => progress == null
                        ? child
                        : widget.photos[i].aspectRatio == null
                        ? const CircularProgressIndicator(color: AppColors.cham200)
                        : AspectRatio(
                            aspectRatio: widget.photos[i].aspectRatio!,
                            child: const Center(child: CircularProgressIndicator(color: AppColors.cham200)),
                          ),
                    errorBuilder: (_, _, _) => Text(
                      'Chưa tải được ảnh. Kiểm tra kết nối mạng.',
                      textAlign: TextAlign.center,
                      style: AppText.body.copyWith(color: AppColors.cham200),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Row(
                children: [
                  Pressable(
                    onPressed: () => Navigator.pop(context),
                    semanticLabel: 'Đóng',
                    builder: (context, pressed) => const SizedBox.square(
                      dimension: AppSize.touch,
                      child: Icon(LucideIcons.x, size: AppSize.iconInBox, color: AppColors.base100),
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.screen),
                    child: Text(
                      '${_index + 1}/$n',
                      style: AppText.bodySm.copyWith(color: AppColors.base100, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
