import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/num_cell.dart';
import '../domain/weather.dart';
import '../domain/weather_text.dart';

/// Chữ to (trên 130%) thì đổi bố cục hàng ngang sang hai dòng.
bool largeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) > 1.3;

/// Lựa chọn điểm: Toàn xã rồi các khu vực. Bỏ "Trung tâm xã" vì đặc tả chỉ có Toàn xã và Khu vực 1 đến 6.
List<({int? id, String name})> weatherChoices(WeatherReport w) => [
  (id: null, name: 'Toàn xã'),
  for (final p in w.points)
    if (p.name != 'Trung tâm xã') (id: p.id, name: p.name),
];

String choiceName(WeatherReport w, int? id) =>
    weatherChoices(w).firstWhere((c) => c.id == id, orElse: () => (id: null, name: 'Toàn xã')).name;

/// Dải ô vuốt ngang. Ô rộng theo cỡ chữ; đủ chỗ thì giãn đều hết bề ngang.
class CellStrip extends StatelessWidget {
  const CellStrip({super.key, required this.count, required this.cell});

  final int count;
  final Widget Function(BuildContext context, int i, double width) cell;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final min = MediaQuery.textScalerOf(context).scale(AppSize.hourCell);
        final visible = math.max(1, (c.maxWidth / min).floor());
        final width = count <= visible ? c.maxWidth / count : math.max(min, c.maxWidth / (visible + 0.5));
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (var i = 0; i < count; i++) cell(context, i, width)],
          ),
        );
      },
    );
  }
}

/// Ô một giờ: giờ, icon, nhiệt độ, mưa. Ô "Bây giờ" nền cham-50.
class HourCell extends StatelessWidget {
  const HourCell({super.key, required this.hour, required this.now, required this.width});

  final WeatherHour hour;
  final bool now;
  final double width;

  @override
  Widget build(BuildContext context) {
    final label = now ? 'Bây giờ' : hhmm(hour.time);
    return MergeSemantics(
      child: Semantics(
        label: '$label, ${fmtTemp(hour.temp)}, ${wmoText(hour.code)}, mưa ${fmtMm(hour.rain)}',
        child: ExcludeSemantics(
          child: _Cell(
            width: width,
            highlight: now,
            label: label,
            icon: wmoIcon(hour.code, hour.time),
            main: fmtTemp(hour.temp),
            mainColor: isCold(hour.temp) ? AppColors.chartCold : AppColors.ink,
            sub: fmtMm(hour.rain),
          ),
        ),
      ),
    );
  }
}

/// Ô một ngày trong dải "7 ngày": thứ, icon, cao nhất, thấp nhất, mưa.
class DayCell extends StatelessWidget {
  const DayCell({super.key, required this.day, required this.today, required this.width});

  final WeatherDay day;
  final DateTime today;
  final double width;

  @override
  Widget build(BuildContext context) {
    final label = dayLabel(day, today);
    final short = label == 'Hôm nay' ? label : weekdayShort(day.date);
    return Semantics(
      label: '$label, ${wmoText(day.code)}, ${fmtTemp(day.min)} đến ${fmtTemp(day.max)}, mưa ${fmtMm(day.rain)}',
      child: ExcludeSemantics(
        child: _Cell(
          width: width,
          highlight: label == 'Hôm nay',
          label: short,
          icon: wmoIcon(day.code, DateTime(2000, 1, 1, 12)),
          main: fmtTemp(day.max),
          mainColor: isCold(day.max) ? AppColors.chartCold : AppColors.ink,
          extra: fmtTemp(day.min),
          sub: fmtMm(day.rain),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.width,
    required this.highlight,
    required this.label,
    required this.icon,
    required this.main,
    required this.mainColor,
    required this.sub,
    this.extra,
  });

  final double width;
  final bool highlight;
  final String label;
  final IconData icon;
  final String main;
  final Color mainColor;
  final String? extra;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: AppSpace.gap),
      decoration: highlight
          ? BoxDecoration(color: AppColors.cham50, borderRadius: BorderRadius.circular(AppRadius.control))
          : null,
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.caption.copyWith(
              color: highlight ? AppColors.primary : AppColors.muted,
              fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Icon(icon, size: AppSize.iconInBox, color: AppColors.primary),
          const SizedBox(height: AppSpace.xs),
          NumCell(
            main,
            width: AppSize.tempCell,
            style: AppText.body.copyWith(fontWeight: FontWeight.w600, color: mainColor),
          ),
          if (extra != null)
            NumCell(
              extra!,
              width: AppSize.tempCell,
              style: AppText.bodySm.copyWith(color: AppColors.muted),
            ),
          Text(sub, maxLines: 1, style: AppText.caption.copyWith(color: AppColors.muted)),
        ],
      ),
    );
  }
}

/// Lời nhắc khi mưa to hoặc rét: nền cap-1-soft.
class ReminderBox extends StatelessWidget {
  const ReminderBox(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.cardGap),
      decoration: BoxDecoration(color: CapLevel.c1.soft, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.thermometerSnowflake, size: AppSize.icon, color: CapLevel.c1.ink),
          const SizedBox(width: AppSpace.gap),
          Expanded(
            child: Text(text, style: AppText.bodySm.copyWith(color: CapLevel.c1.ink)),
          ),
        ],
      ),
    );
  }
}

/// Ô chỉ số: icon và tên, số lớn, dòng phụ.
class MetricTile extends StatelessWidget {
  const MetricTile({super.key, required this.icon, required this.label, required this.value, this.sub, this.valueIcon});

  final IconData icon;
  final String label;
  final String value;
  final String? sub;
  final Widget? valueIcon;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpace.cardGap),
        decoration: BoxDecoration(
          color: AppColors.base100,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: AppSize.iconInButton, color: AppColors.la700),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Text(label, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Row(
              children: [
                Flexible(child: Text(value, style: AppText.h2)),
                if (valueIcon != null) ...[const SizedBox(width: AppSpace.xs), valueIcon!],
              ],
            ),
            if (sub != null) Text(sub!, style: AppText.caption.copyWith(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

/// Mũi tên chỉ hướng gió thổi tới.
class WindArrow extends StatelessWidget {
  const WindArrow(this.from, {super.key});

  final double from;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: (from + 180) * math.pi / 180,
    child: const Icon(LucideIcons.arrowUp, size: AppSize.icon, color: AppColors.primary),
  );
}

/// Các ngày tới: thứ, icon, thấp nhất, thanh nhiệt độ, cao nhất, mưa.
class DailyList extends StatelessWidget {
  const DailyList({super.key, required this.days, required this.today});

  final List<WeatherDay> days;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final lo = days.map((d) => d.min).reduce(math.min);
    final hi = days.map((d) => d.max).reduce(math.max);
    final large = largeText(context);
    final anyCold = days.any((d) => isCold(d.min));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < days.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          _DayRow(day: days[i], label: dayLabel(days[i], today), lo: lo, hi: hi, large: large),
        ],
        if (anyCold) ...[
          const SizedBox(height: AppSpace.gap),
          Text('Số màu tím: dưới 13°, rét đậm, rét hại.', style: AppText.caption.copyWith(color: AppColors.muted)),
        ],
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.label, required this.lo, required this.hi, required this.large});

  final WeatherDay day;
  final String label;
  final double lo;
  final double hi;
  final bool large;

  @override
  Widget build(BuildContext context) {
    TextStyle temp(double t) =>
        AppText.body.copyWith(fontWeight: FontWeight.w600, color: isCold(t) ? AppColors.chartCold : AppColors.ink);
    final name = Text(label, style: AppText.body.copyWith(fontWeight: FontWeight.w600));
    final icon = Icon(wmoIcon(day.code, DateTime(2000, 1, 1, 12)), size: AppSize.iconInBox, color: AppColors.primary);
    final rain = Text(
      fmtMm(day.rain),
      textAlign: TextAlign.end,
      style: AppText.bodySm.copyWith(color: AppColors.ink2),
    );
    final range = Row(
      children: [
        NumCell(fmtTemp(day.min), width: AppSize.tempCell, style: temp(day.min)),
        Expanded(
          child: _TempBar(min: day.min, max: day.max, lo: lo, hi: hi),
        ),
        NumCell(fmtTemp(day.max), width: AppSize.tempCell, style: temp(day.max)),
      ],
    );
    return Semantics(
      label: '$label, ${wmoText(day.code)}, ${fmtTemp(day.min)} đến ${fmtTemp(day.max)}, mưa ${fmtMm(day.rain)}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.cardGap),
          child: large
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: name),
                        icon,
                        const SizedBox(width: AppSpace.gap),
                        rain,
                      ],
                    ),
                    const SizedBox(height: AppSpace.xs),
                    range,
                  ],
                )
              : Row(
                  children: [
                    SizedBox(width: MediaQuery.textScalerOf(context).scale(AppSize.dayLabel), child: name),
                    icon,
                    const SizedBox(width: AppSpace.gap),
                    Expanded(child: range),
                    SizedBox(width: MediaQuery.textScalerOf(context).scale(AppSize.rainCell), child: rain),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Thanh nhiệt độ: đoạn từ thấp nhất tới cao nhất của ngày trên thang cả tuần, lạnh cham-500 tới nóng chart-temp.
class _TempBar extends StatelessWidget {
  const _TempBar({required this.min, required this.max, required this.lo, required this.hi});

  final double min;
  final double max;
  final double lo;
  final double hi;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      child: LayoutBuilder(
        builder: (context, c) {
          final span = math.max(hi - lo, 1);
          final left = (min - lo) / span * c.maxWidth;
          final width = math.max((max - min) / span * c.maxWidth, AppSize.tempBar);
          final radius = BorderRadius.circular(AppSize.tempBar / 2);
          return Container(
            height: AppSize.tempBar,
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(color: AppColors.base200, borderRadius: radius),
            child: Container(
              margin: EdgeInsets.only(left: math.min(left, c.maxWidth - width)),
              width: width,
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: const LinearGradient(colors: [AppColors.cham500, AppColors.chartTemp]),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Một điểm trong "So sánh các điểm".
class PointCard extends StatelessWidget {
  const PointCard(this.point, {super.key});

  final PointNow point;

  @override
  Widget build(BuildContext context) {
    final detail = '${point.condition} · đã mưa ${fmtMm(point.rain)}';
    return Semantics(
      label: '${point.name}, ${fmtTemp(point.temp)}, $detail',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(AppSpace.card),
          decoration: BoxDecoration(
            color: AppColors.base100,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Row(
            children: [
              Icon(meteoconIcon(point.icon), size: AppSize.iconInBox, color: AppColors.primary),
              const SizedBox(width: AppSpace.cardGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(point.name, style: AppText.h3),
                    Text(detail, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.gap),
              Text(
                fmtTemp(point.temp),
                style: AppText.h2.copyWith(color: isCold(point.temp) ? AppColors.chartCold : AppColors.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
