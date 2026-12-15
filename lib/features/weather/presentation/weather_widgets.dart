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
        label: [
          label,
          if (hour.temp case final t?) fmtTemp(t),
          if (hour.code case final c?) wmoText(c),
          if (hour.rain case final r?) 'mưa ${fmtMm(r)}',
        ].join(', '),
        child: ExcludeSemantics(
          child: _Cell(
            width: width,
            highlight: now,
            label: label,
            icon: hour.code == null ? null : wmoIcon(hour.code!, hour.time),
            main: hour.temp,
            sub: hour.rain,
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
      label: _daySemantics(label, day),
      child: ExcludeSemantics(
        child: _Cell(
          width: width,
          highlight: label == 'Hôm nay',
          label: short,
          icon: day.code == null ? null : wmoIcon(day.code!, _noon),
          main: day.max,
          extra: day.min,
          sub: day.rain,
        ),
      ),
    );
  }
}

/// Icon của cả ngày lấy bản ban ngày.
final _noon = DateTime(2000, 1, 1, 12);

/// "Hôm nay, Mưa phùn, 12° đến 17°, mưa 3,4 mm"; số liệu nào thiếu thì bỏ.
String _daySemantics(String label, WeatherDay day) => [
  label,
  if (day.code case final c?) wmoText(c),
  if ([?day.min, ?day.max] case final t when t.isNotEmpty) t.map(fmtTemp).join(' đến '),
  if (day.rain case final r?) 'mưa ${fmtMm(r)}',
].join(', ');

/// Lượng mưa trên một dòng: số và "mm" luôn liền nhau, thiếu chỗ thì co chữ.
class _Rain extends StatelessWidget {
  const _Rain(this.mm, {required this.style, this.alignment = Alignment.center});

  final double mm;
  final TextStyle style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(fmtMm(mm), style: style, maxLines: 1, softWrap: false),
  );
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.width,
    required this.highlight,
    required this.label,
    required this.icon,
    required this.main,
    required this.sub,
    this.extra,
  });

  final double width;
  final bool highlight;
  final String label;
  final IconData? icon;

  /// Nhiệt độ chính, nhiệt độ phụ, mưa (mm). Null thì ẩn.
  final double? main;
  final double? extra;
  final double? sub;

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
          if (icon != null) ...[
            Icon(icon, size: AppSize.iconInBox, color: AppColors.primary),
            const SizedBox(height: AppSpace.xs),
          ],
          if (main case final t?)
            NumCell(
              fmtTemp(t),
              width: AppSize.tempCell,
              style: AppText.body.copyWith(
                fontWeight: FontWeight.w600,
                color: isCold(t) ? AppColors.chartCold : AppColors.ink,
              ),
            ),
          if (extra case final t?)
            NumCell(
              fmtTemp(t),
              width: AppSize.tempCell,
              style: AppText.bodySm.copyWith(color: AppColors.muted),
            ),
          if (sub case final mm?) _Rain(mm, style: AppText.caption.copyWith(color: AppColors.muted)),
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
    final temps = [
      for (final d in days) ...[?d.min, ?d.max],
    ];
    final lo = temps.fold(double.infinity, math.min);
    final hi = temps.fold(double.negativeInfinity, math.max);
    final anyCold = temps.any(isCold);
    final columns =
        MediaQuery.textScalerOf(context).scale(AppSize.dayLabel + AppSize.rainCell + 2 * AppSize.tempCell) +
        AppSize.iconInBox +
        AppSpace.gap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < days.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          LayoutBuilder(
            builder: (context, c) => _DayRow(
              day: days[i],
              label: dayLabel(days[i], today),
              lo: lo,
              hi: hi,
              // Chữ 1,3 lần trên máy rộng 360 đã hết chỗ cho thanh nhiệt độ: chuyển sang hai dòng.
              twoLines: c.maxWidth - columns < AppSize.tempBarMin,
            ),
          ),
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
  const _DayRow({required this.day, required this.label, required this.lo, required this.hi, required this.twoLines});

  final WeatherDay day;
  final String label;
  final double lo;
  final double hi;
  final bool twoLines;

  @override
  Widget build(BuildContext context) {
    TextStyle temp(double t) =>
        AppText.body.copyWith(fontWeight: FontWeight.w600, color: isCold(t) ? AppColors.chartCold : AppColors.ink);
    final name = Text(label, style: AppText.body.copyWith(fontWeight: FontWeight.w600));
    // Thiếu số liệu thì ô để trống, các cột khác vẫn thẳng hàng.
    final icon = day.code == null
        ? const SizedBox(width: AppSize.iconInBox)
        : Icon(wmoIcon(day.code!, _noon), size: AppSize.iconInBox, color: AppColors.primary);
    final rain = day.rain == null
        ? const SizedBox.shrink()
        : _Rain(
            day.rain!,
            alignment: Alignment.centerRight,
            style: AppText.bodySm.copyWith(color: AppColors.ink2),
          );
    Widget cell(double? t) => t == null
        ? const NumCell('', width: AppSize.tempCell)
        : NumCell(fmtTemp(t), width: AppSize.tempCell, style: temp(t));
    final range = Row(
      children: [
        cell(day.min),
        Expanded(
          child: day.min == null || day.max == null
              ? const SizedBox.shrink()
              : _TempBar(min: day.min!, max: day.max!, lo: lo, hi: hi),
        ),
        cell(day.max),
      ],
    );
    return Semantics(
      label: _daySemantics(label, day),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.cardGap),
          child: twoLines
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
    final detail = [
      ?point.condition,
      if (point.rain case final r?) 'đã mưa ${fmtMm(r).replaceFirst(' ', '\u00A0')}',
    ].join(' · ');
    final temp = point.temp;
    return Semantics(
      label: [point.name, if (temp != null) fmtTemp(temp), if (detail.isNotEmpty) detail].join(', '),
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
              if (point.icon case final icon?) ...[
                Icon(meteoconIcon(icon), size: AppSize.iconInBox, color: AppColors.primary),
                const SizedBox(width: AppSpace.cardGap),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(point.name, style: AppText.h3),
                    if (detail.isNotEmpty) Text(detail, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                  ],
                ),
              ),
              if (temp != null) ...[
                const SizedBox(width: AppSpace.gap),
                Text(
                  fmtTemp(temp),
                  style: AppText.h2.copyWith(color: isCold(temp) ? AppColors.chartCold : AppColors.ink),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
