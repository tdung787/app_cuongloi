import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/section_title.dart';
import '../../../core/widgets/state_views.dart';
import '../../weather/data/weather_repository.dart';
import '../../weather/domain/weather.dart';
import '../../weather/presentation/weather_backdrop.dart';
import '../../weather/presentation/weather_page.dart';
import '../../weather/presentation/weather_widgets.dart';

/// Thẻ thời tiết Trang chủ: ảnh nền, ô chọn điểm, nhiệt độ; Độ ẩm, Gió, Đã mưa; Theo giờ / 7 ngày.
class HomeWeatherCard extends ConsumerStatefulWidget {
  const HomeWeatherCard({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  ConsumerState<HomeWeatherCard> createState() => _HomeWeatherCardState();
}

class _HomeWeatherCardState extends ConsumerState<HomeWeatherCard> {
  int _tab = 0; // Theo giờ / 7 ngày

  @override
  Widget build(BuildContext context) {
    final weather = ref.watch(currentWeatherProvider);
    final point = ref.watch(selectedPointProvider).value;
    final w = weather.value?.data;
    if (w == null) {
      return weather.hasError ? ErrorRetry(onRetry: widget.onRetry) : const SkeletonCard(height: 420, media: 150);
    }
    final hours = w.nextHours(24);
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
                // Rộng hết hàng để giờ cập nhật dạt sang phải (Wrap tự co theo nội dung).
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpace.gap,
                    runSpacing: AppSpace.gap,
                    children: [
                      _PointButton(name: choiceName(w, point), onPressed: () => _choosePoint(w, point)),
                      if (w.updatedAt case final t?) UpdatedAt(t, color: AppColors.base100),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.card),
                BigTemp(report: w),
              ],
            ),
          ),
          _Metrics(report: w),
          if (hours.isNotEmpty || w.days.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpace.cardGap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Thiếu một trong hai danh sách thì không có gì để chuyển.
                  if (hours.isNotEmpty && w.days.isNotEmpty) ...[
                    AppSegmented(
                      options: const ['Theo giờ', '7 ngày'],
                      selected: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: AppSpace.cardGap),
                  ],
                  if (w.days.isEmpty || (_tab == 0 && hours.isNotEmpty))
                    CellStrip(
                      count: hours.length,
                      cell: (context, i, width) => HourCell(hour: hours[i], now: i == 0, width: width),
                    )
                  else
                    CellStrip(
                      count: w.days.length,
                      cell: (context, i, width) => DayCell(day: w.days[i], today: w.current.time, width: width),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _choosePoint(WeatherReport w, int? current) {
    showAppSheet<void>(
      context,
      title: 'Chọn điểm thời tiết',
      builder: (sheet) => Column(
        children: [
          for (final c in weatherChoices(w))
            Pressable(
              onPressed: () {
                ref.read(selectedPointProvider.notifier).select(c.id);
                Navigator.pop(sheet);
              },
              selected: c.id == current,
              semanticLabel: c.name,
              builder: (context, pressed) => Container(
                color: pressed ? AppColors.cham50 : null,
                padding: const EdgeInsets.symmetric(vertical: AppSpace.cardGap),
                child: Row(
                  children: [
                    Expanded(child: Text(c.name, style: AppText.body)),
                    if (c.id == current) const Icon(LucideIcons.check, size: AppSize.icon, color: AppColors.primary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PointButton extends StatelessWidget {
  const _PointButton({required this.name, required this.onPressed});

  final String name;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      radius: AppRadius.control,
      semanticLabel: 'Điểm thời tiết: $name. Chạm để đổi',
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.cardGap, vertical: AppSpace.gap),
        decoration: BoxDecoration(
          color: pressed ? AppColors.cham50 : AppColors.base100,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(name, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(width: AppSpace.xs),
            const Icon(LucideIcons.chevronDown, size: AppSize.iconInButton, color: AppColors.ink),
          ],
        ),
      ),
    );
  }
}

/// Độ ẩm, Gió, Đã mưa: 3 ô ngăn bằng vạch; chữ to thì xếp dọc.
class _Metrics extends StatelessWidget {
  const _Metrics({required this.report});

  final WeatherReport report;

  @override
  Widget build(BuildContext context) {
    final c = report.current;
    final items = [
      if (c.humidity case final h?) _Metric(icon: LucideIcons.droplets, label: 'Độ ẩm', value: '$h%'),
      if (c.wind case final v?) _Metric(icon: LucideIcons.wind, label: 'Gió', value: '${fmtNum(v, digits: 0)} km/h'),
      if (report.rainToday case final mm?) _Metric(icon: LucideIcons.cloudRain, label: 'Đã mưa', value: fmtMm(mm)),
    ];
    if (largeText(context)) {
      return Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[if (i > 0) const Divider(height: 1), items[i]],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const VerticalDivider(width: 1),
            Expanded(child: items[i]),
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.cardGap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: AppSize.chipIcon, color: AppColors.la700),
                const SizedBox(width: AppSpace.xs),
                Flexible(
                  child: Text(label, style: AppText.caption.copyWith(color: AppColors.ink2)),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Text(value, style: AppText.h3),
          ],
        ),
      ),
    );
  }
}
