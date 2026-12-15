import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/cached_loader.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_chip.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/section_title.dart';
import '../../../core/widgets/state_views.dart';
import '../data/weather_repository.dart';
import '../domain/weather.dart';
import '../domain/weather_text.dart';
import 'rain_temp_chart.dart';
import 'weather_backdrop.dart';
import 'weather_widgets.dart';

/// Màn Thời tiết (mục 3).
class WeatherPage extends ConsumerWidget {
  const WeatherPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final point = ref.watch(selectedPointProvider).value;
    final weather = ref.watch(currentWeatherProvider);
    final pointsNow = ref.watch(pointsNowProvider);

    Future<void> refresh() => Future.wait([
      ref.read(weatherProvider(point).notifier).refresh(),
      ref.read(pointsNowProvider.notifier).refresh(),
    ]);

    final offline = [weather.value, pointsNow.value].whereType<Cached<Object>>().where((c) => c.offline);
    final report = weather.value?.data;
    // Chưa có dữ liệu nào và tải lỗi: một khối báo lỗi cho cả màn, không lặp ở từng mục.
    final failed = report == null && weather.hasError;

    return RefreshIndicator(
      onRefresh: refresh,
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.section),
        children: [
          if (offline.isNotEmpty)
            OfflineBanner(dataTime: offline.map((c) => c.savedAt).reduce((a, b) => a.isBefore(b) ? a : b)),
          const SizedBox(height: AppSpace.cardGap),
          if (report != null) _PointChips(report: report, selected: point) else if (!failed) const _ChipsSkeleton(),
          const SizedBox(height: AppSpace.cardGap),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
            child: switch (weather) {
              _ when report != null => _WeatherBody(report: report, point: point),
              AsyncError() => ErrorRetry(onRetry: refresh),
              _ => const _WeatherSkeleton(),
            },
          ),
          if (!failed || pointsNow.hasValue) ...[
            const SizedBox(height: AppSpace.section),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
              child: _Compare(pointsNow: pointsNow, onRetry: () => ref.read(pointsNowProvider.notifier).refresh()),
            ),
          ],
        ],
      ),
    );
  }
}

class _PointChips extends ConsumerWidget {
  const _PointChips({required this.report, required this.selected});

  final WeatherReport report;
  final int? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
      child: Row(
        children: [
          for (final c in weatherChoices(report)) ...[
            AppChip(
              label: c.name,
              selected: c.id == selected,
              onPressed: () => ref.read(selectedPointProvider.notifier).select(c.id),
            ),
            const SizedBox(width: AppSpace.gap),
          ],
        ],
      ),
    );
  }
}

class _ChipsSkeleton extends StatelessWidget {
  const _ChipsSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: AppSpace.screen),
    child: Row(
      children: [
        SkeletonBox(width: 88, height: AppSize.touch, radius: AppSize.touch / 2, color: AppColors.base100),
        SizedBox(width: AppSpace.gap),
        SkeletonBox(width: 96, height: AppSize.touch, radius: AppSize.touch / 2, color: AppColors.base100),
        SizedBox(width: AppSpace.gap),
        SkeletonBox(width: 96, height: AppSize.touch, radius: AppSize.touch / 2, color: AppColors.base100),
      ],
    ),
  );
}

class _WeatherBody extends StatefulWidget {
  const _WeatherBody({required this.report, required this.point});

  final WeatherReport report;
  final int? point;

  @override
  State<_WeatherBody> createState() => _WeatherBodyState();
}

class _WeatherBodyState extends State<_WeatherBody> {
  int _span = 0; // 24 giờ / 48 giờ / 3 ngày

  @override
  Widget build(BuildContext context) {
    final w = widget.report;
    final now = w.current;
    final updated = w.updatedAt;
    final past = w.past24h;
    final hours = w.nextHours(const [24, 48, 72][_span]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _NowCard(report: w, pointName: choiceName(w, widget.point)),
        ..._pair(
          w.rainNext24h == null
              ? null
              : MetricTile(
                  icon: LucideIcons.cloudRain,
                  label: 'Mưa 24 giờ tới',
                  value: fmtMm(w.rainNext24h!),
                  sub: 'Đến ${hhmm(w.next24hEnd)} ngày ${ddmm(w.next24hEnd)}',
                ),
          w.rainPast24h == null
              ? null
              : MetricTile(
                  icon: LucideIcons.cloudRain,
                  label: 'Mưa 24 giờ qua',
                  value: fmtMm(w.rainPast24h!),
                  sub: 'Từ ${hhmm(past.first.time)} ngày ${ddmm(past.first.time)}',
                ),
        ),
        ..._pair(
          now.humidity == null
              ? null
              : MetricTile(
                  icon: LucideIcons.droplets,
                  label: 'Độ ẩm',
                  value: '${now.humidity}%',
                  sub: updated == null ? null : 'Cập nhật ${hhmm(updated)}',
                ),
          now.wind == null
              ? null
              : MetricTile(
                  icon: LucideIcons.wind,
                  label: 'Gió',
                  value: '${fmtNum(now.wind!, digits: 0)} km/h',
                  valueIcon: now.windFrom == null ? null : WindArrow(now.windFrom!),
                  sub: now.windFrom == null ? null : windText(now.windFrom!),
                ),
        ),
        if (hours.any((h) => h.rain != null || h.temp != null)) ...[
          const SizedBox(height: AppSpace.cardGap),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle('Mưa và nhiệt độ', updatedAt: updated),
                const SizedBox(height: AppSpace.cardGap),
                AppSegmented(
                  options: const ['24 giờ', '48 giờ', '3 ngày'],
                  selected: _span,
                  onChanged: (i) => setState(() => _span = i),
                ),
                const SizedBox(height: AppSpace.cardGap),
                RainTempChart(hours: hours, source: w.source),
              ],
            ),
          ),
        ],
        if (w.days.isNotEmpty) ...[
          const SizedBox(height: AppSpace.cardGap),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle('Các ngày tới', updatedAt: updated),
                const SizedBox(height: AppSpace.xs),
                DailyList(days: w.days, today: now.time),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Hai ô kèm khoảng trống phía trên; thiếu số liệu thì chỉ còn ô kia, thiếu cả hai thì bỏ hẳn hàng.
List<Widget> _pair(Widget? a, Widget? b) => [
  if (a != null || b != null) ...[
    const SizedBox(height: AppSpace.cardGap),
    if (a != null && b != null) _Pair(a, b) else (a ?? b)!,
  ],
];

/// Hai ô cạnh nhau, cao bằng nhau; chữ to thì xếp chồng.
class _Pair extends StatelessWidget {
  const _Pair(this.a, this.b);

  final Widget a;
  final Widget b;

  @override
  Widget build(BuildContext context) {
    if (largeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          a,
          const SizedBox(height: AppSpace.cardGap),
          b,
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: AppSpace.cardGap),
          Expanded(child: b),
        ],
      ),
    );
  }
}

/// Thẻ "Bây giờ": ảnh nền, nhiệt độ, mô tả, ngày mai, 5 giờ tới, lời nhắc.
class _NowCard extends StatelessWidget {
  const _NowCard({required this.report, required this.pointName});

  final WeatherReport report;
  final String pointName;

  @override
  Widget build(BuildContext context) {
    final w = report;
    final onPhoto = AppText.bodySm.copyWith(color: AppColors.base100);
    final tomorrow = tomorrowText(w);
    final hours = w.nextHours(5);
    final notes = reminders(w);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WeatherBackdrop(
            code: w.current.code,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity, // Wrap tự co theo nội dung; giãn ra để giờ cập nhật dạt sang phải
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: AppSpace.gap,
                    children: [
                      Semantics(
                        header: true,
                        child: Text('Bây giờ · $pointName', style: onPhoto.copyWith(fontWeight: FontWeight.w600)),
                      ),
                      if (w.updatedAt case final t?) UpdatedAt(t, color: AppColors.base100),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.cardGap),
                BigTemp(report: w),
                if (tomorrow != null) ...[const SizedBox(height: AppSpace.gap), Text(tomorrow, style: onPhoto)],
              ],
            ),
          ),
          if (hours.isNotEmpty || notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpace.cardGap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hours.isNotEmpty)
                    CellStrip(
                      count: hours.length,
                      cell: (context, i, width) => HourCell(hour: hours[i], now: i == 0, width: width),
                    ),
                  for (final (i, n) in notes.indexed) ...[
                    if (i > 0 || hours.isNotEmpty) const SizedBox(height: AppSpace.cardGap),
                    ReminderBox(n),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Nhiệt độ 48, icon và mô tả; chữ to thì mô tả xuống dòng.
class BigTemp extends StatelessWidget {
  const BigTemp({super.key, required this.report});

  final WeatherReport report;

  @override
  Widget build(BuildContext context) {
    final c = report.current;
    final text = nowText(report);
    return Semantics(
      label: ['Nhiệt độ ${fmtTemp(report.currentTemp)}', if (text.isNotEmpty) text].join(', '),
      child: ExcludeSemantics(
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: AppSpace.cardGap,
          children: [
            Text(fmtTemp(report.currentTemp), style: AppText.temp.copyWith(color: AppColors.base100)),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (c.code case final code?)
                  Icon(wmoIcon(code, c.time), size: AppSize.weatherIcon, color: AppColors.base100),
                if (text.isNotEmpty) Text(text, style: AppText.h3.copyWith(color: AppColors.base100)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare({required this.pointsNow, required this.onRetry});

  final AsyncValue<Cached<List<PointNow>>> pointsNow;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final data = pointsNow.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('So sánh các điểm', updatedAt: data?.savedAt),
        const SizedBox(height: AppSpace.cardGap),
        if (data != null)
          for (final p in data.data) ...[PointCard(p), const SizedBox(height: AppSpace.cardGap)]
        else if (pointsNow.hasError)
          ErrorRetry(onRetry: onRetry)
        else
          for (var i = 0; i < 3; i++) ...[const SkeletonCard(height: 76), const SizedBox(height: AppSpace.cardGap)],
      ],
    );
  }
}

/// Khung xương đúng hình các thẻ.
class _WeatherSkeleton extends StatelessWidget {
  const _WeatherSkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SkeletonCard(height: 300),
      SizedBox(height: AppSpace.cardGap),
      Row(
        children: [
          Expanded(child: SkeletonCard(height: 96)),
          SizedBox(width: AppSpace.cardGap),
          Expanded(child: SkeletonCard(height: 96)),
        ],
      ),
      SizedBox(height: AppSpace.cardGap),
      SkeletonCard(height: 320),
    ],
  );
}
