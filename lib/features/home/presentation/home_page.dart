import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/cached_loader.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/section_title.dart';
import '../../../core/widgets/state_views.dart';
import '../../danger/presentation/danger_strip.dart';
import '../../map/data/map_prefs.dart';
import '../../map/domain/map_point.dart';
import '../../news/data/news_repository.dart';
import '../../news/presentation/news_card.dart';
import '../../weather/data/weather_repository.dart';
import '../data/home_repository.dart';
import '../domain/home_data.dart';
import 'home_weather_card.dart';
import 'mini_map.dart';
import 'quick_links.dart';
import 'situation_card.dart';
import 'warning_banner.dart';

/// Trang chủ (mục 1). Kéo xuống để tải lại toàn bộ.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static const _latestNews = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeProvider);
    final weather = ref.watch(currentWeatherProvider);
    final news = ref.watch(newsFirstPageProvider(null));
    final point = ref.watch(selectedPointProvider).value;

    Future<void> refreshWeather() => ref.read(weatherProvider(point).notifier).refresh();
    Future<void> refresh() => Future.wait([
      ref.read(homeProvider.notifier).refresh(),
      refreshWeather(),
      ref.read(newsFirstPageProvider(null).notifier).refresh(),
    ]);

    final offline = [home.value, weather.value, news.value].whereType<Cached<Object>>().where((c) => c.offline);
    final data = home.value?.data;
    // Chưa có dữ liệu nào và tải lỗi: một khối báo lỗi cho cả màn, không lặp ở từng thẻ.
    final failed = data == null && home.hasError && weather.value == null && weather.hasError;
    void openNews() => context.go('/tin-tuc');
    final warnings = data?.warnings ?? const [];

    return RefreshIndicator(
      onRefresh: refresh,
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.section),
        children: [
          if (offline.isNotEmpty)
            OfflineBanner(
              dataTime: offline
                  .map((c) => c.data is HomeData ? (c.data as HomeData).serverNow ?? c.savedAt : c.savedAt)
                  .reduce((a, b) => a.isBefore(b) ? a : b),
            ),
          if (warnings.isNotEmpty)
            WarningBanner(
              warnings: warnings,
              // "Xem" mở bản tin cấp cao nhất đang hiện trên dải.
              onView: () => context.go('/tin-tuc/canh-bao/${warnings.first.id}'),
            ),
          // Trong vùng 300 m của điểm Cao, Rất cao (mục 19).
          DangerStrip(
            onView: (p) {
              ref.read(mapFocusProvider.notifier).set(PointHit(p));
              context.go('/ban-do');
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.card, AppSpace.screen, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: failed
                  ? [ErrorRetry(onRetry: refresh)]
                  : [
                      HomeWeatherCard(onRetry: refreshWeather),
                      const SizedBox(height: AppSpace.cardGap),
                      if (data != null)
                        SituationCard(situation: data.situation)
                      else if (home.hasError)
                        ErrorRetry(onRetry: () => ref.read(homeProvider.notifier).refresh())
                      else
                        const SkeletonCard(height: 480),
                      const SizedBox(height: AppSpace.cardGap),
                      MiniMap(onOpen: () => context.go('/ban-do')),
                      const SizedBox(height: AppSpace.section),
                      const SectionTitle('Tin mới'),
                      const SizedBox(height: AppSpace.cardGap),
                      ...switch (news) {
                        _ when news.value != null && news.value!.data.items.isEmpty => [
                          const EmptyState('Chưa có tin nào.'),
                        ],
                        _ when news.value != null => [
                          for (final item in news.value!.data.items.take(_latestNews)) ...[
                            NewsCard(item: item, onPressed: () => context.go('/tin-tuc/${item.slug}')),
                            const SizedBox(height: AppSpace.cardGap),
                          ],
                          SizedBox(
                            width: double.infinity,
                            child: AppButton(
                              label: 'Xem tất cả',
                              variant: AppButtonVariant.outline,
                              onPressed: openNews,
                            ),
                          ),
                        ],
                        AsyncError() => [
                          ErrorRetry(onRetry: () => ref.read(newsFirstPageProvider(null).notifier).refresh()),
                        ],
                        _ => [
                          for (var i = 0; i < 3; i++) ...[
                            const SkeletonCard(height: 122),
                            const SizedBox(height: AppSpace.cardGap),
                          ],
                        ],
                      },
                    ],
            ),
          ),
          if (data != null) ...[
            const SizedBox(height: AppSpace.section),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.screen),
              child: SectionTitle('Liên kết nhanh'),
            ),
            const SizedBox(height: AppSpace.cardGap),
            const QuickLinks(links: quickLinks),
          ],
        ],
      ),
    );
  }
}
