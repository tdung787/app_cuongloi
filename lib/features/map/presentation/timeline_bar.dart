import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/pressable.dart';
import '../domain/forecast.dart';

/// Tốc độ phát của thanh thời gian.
const timelineSpeeds = [1, 2, 4];

/// "hôm nay", "ngày mai", "hôm qua", không thì thứ ("T5").
String relativeDay(DateTime t, DateTime today) {
  final d = DateTime(t.year, t.month, t.day).difference(DateTime(today.year, today.month, today.day)).inDays;
  return switch (d) {
    0 => 'hôm nay',
    1 => 'ngày mai',
    -1 => 'hôm qua',
    _ => weekdayShort(t),
  };
}

/// Giờ đang xem: "14:00 hôm nay, 08/12" (gọn) hoặc "14:00, 08/12"; ngày "hôm nay, 08/12"; tuần "Tuần 07/12 – 13/12".
String frameLabel(ForecastPeriod period, DateTime t, DateTime today, {bool relative = true}) => switch (period) {
  ForecastPeriod.gio => relative ? '${hhmm(t)} ${relativeDay(t, today)}, ${ddmm(t)}' : hhmmDdmm(t),
  ForecastPeriod.ngay => '${relativeDay(t, today)}, ${ddmm(t)}',
  ForecastPeriod.tuan => 'Tuần ${ddmm(t)} – ${ddmm(t.add(const Duration(days: 6)))}',
};

/// Thanh thời gian ở đáy bản đồ, chỉ hiện khi có lớp lưới (đặc tả mục 2, bảng 3 dạng).
/// Thu gọn: tên lớp, giờ đang xem, nút phát, nút mở rộng. Mở rộng thêm tốc độ, dòng ngày có vạch màu theo mức
/// cao nhất trong ngày và dòng ô giờ vuốt ngang. Lớp theo ngày hay tuần chỉ có một dòng ô.
/// Giảm chuyển động (cài đặt máy): ẩn nút phát và tốc độ.
class TimelineBar extends StatefulWidget {
  const TimelineBar({
    super.key,
    required this.layer,
    required this.frames,
    required this.index,
    required this.today,
    required this.expanded,
    required this.playing,
    required this.speed,
    required this.onSelect,
    required this.onPlay,
    required this.onSpeed,
    required this.onToggle,
    this.status,
  });

  final ForecastLayer layer;
  final List<ForecastFrame> frames;
  final int index;
  final DateTime today;
  final bool expanded;
  final bool playing;
  final int speed;
  final ValueChanged<int> onSelect;
  final VoidCallback onPlay;
  final ValueChanged<int> onSpeed;
  final VoidCallback onToggle;

  /// Thay cho giờ đang xem khi đang tải hay lỗi (ví dụ nút "Thử lại").
  final Widget? status;

  @override
  State<TimelineBar> createState() => _TimelineBarState();
}

class _TimelineBarState extends State<TimelineBar> {
  final _selectedDay = GlobalKey();
  final _selectedCell = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(TimelineBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index || old.expanded != widget.expanded || old.layer != widget.layer) _reveal();
  }

  /// Cuộn ô đang chọn vào giữa dòng.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final key in [_selectedDay, _selectedCell]) {
        final c = key.currentContext;
        if (c != null && c.mounted) Scrollable.ensureVisible(c, alignment: 0.5);
      }
    });
  }

  Color _levelColor(double? v) => widget.layer.levelOf(v)?.color ?? AppColors.line;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final frame = w.frames[w.index];
    final canPlay = !MediaQuery.disableAnimationsOf(context);
    final hourly = w.layer.period == ForecastPeriod.gio;
    // Chữ to: 3 nút tốc độ lấn chỗ giờ đang xem, gộp thành một nút bấm đổi vòng 1x → 2x → 4x.
    final oneSpeed = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.05;

    // Cao theo đặc tả ở cỡ chữ thường; chữ to (giới hạn 1,3 lần) thì cao thêm vài điểm, không cắt chữ.
    final head = ConstrainedBox(
      constraints: BoxConstraints(minHeight: w.expanded ? Pending.timelineRow : Pending.timelineCollapsed),
      child: Row(
        children: [
          if (canPlay) ...[
            _Square(
              icon: w.playing ? LucideIcons.pause : LucideIcons.play,
              label: w.playing ? 'Tạm dừng' : 'Phát',
              filled: true,
              onPressed: w.onPlay,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(layerName(w.layer), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.cardTitle),
                w.status ??
                    Text(
                      frameLabel(w.layer.period, frame.time, w.today, relative: !w.expanded),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodySm.copyWith(color: AppColors.ink2),
                    ),
              ],
            ),
          ),
          if (w.expanded && canPlay && oneSpeed)
            Padding(
              padding: const EdgeInsets.only(left: AppSpace.xs),
              child: _Square(
                text: '${w.speed}x',
                label: 'Tốc độ ${w.speed}x, chạm để đổi',
                small: true,
                onPressed: () =>
                    w.onSpeed(timelineSpeeds[(timelineSpeeds.indexOf(w.speed) + 1) % timelineSpeeds.length]),
              ),
            )
          else if (w.expanded && canPlay)
            for (final s in timelineSpeeds)
              Padding(
                padding: EdgeInsets.zero, // vùng chạm 44 quanh nút 36 đã chừa khoảng giữa hai nút
                child: _Square(
                  text: '${s}x',
                  label: 'Tốc độ ${s}x',
                  filled: s == w.speed,
                  small: true,
                  selected: s == w.speed,
                  onPressed: () => w.onSpeed(s),
                ),
              ),
          _Square(
            icon: w.expanded ? LucideIcons.chevronDown : LucideIcons.chevronUp,
            label: w.expanded ? 'Thu gọn thanh thời gian' : 'Mở rộng thanh thời gian',
            onPressed: w.onToggle,
          ),
        ],
      ),
    );

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.base100,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      padding: EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.screen, w.expanded ? Pending.timelinePad / 2 : 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head,
          if (w.expanded) ...[if (hourly) _days(frame), _cells(frame, hourly)],
        ],
      ),
    );
  }

  /// Dòng ngày: nhãn "T3 08", vạch màu theo mức cao nhất trong ngày.
  Widget _days(ForecastFrame current) {
    final w = widget;
    final days = <DateTime, List<int>>{};
    for (var i = 0; i < w.frames.length; i++) {
      final t = w.frames[i].time;
      days.putIfAbsent(DateTime(t.year, t.month, t.day), () => []).add(i);
    }
    final today = DateTime(current.time.year, current.time.month, current.time.day);
    return SizedBox(
      height: Pending.timelineDayRow,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final e in days.entries)
              _Day(
                key: e.key == today ? _selectedDay : null,
                label: '${weekdayShort(e.key)} ${e.key.day.toString().padLeft(2, '0')}',
                semantic: '${weekdayShort(e.key)}, ${ddmm(e.key)}',
                selected: e.key == today,
                bar: _levelColor(
                  e.value
                      .map((i) => w.frames[i].max[w.layer.key])
                      .whereType<double>()
                      .fold<double?>(null, (a, b) => a == null || b > a ? b : a),
                ),
                // Chọn ngày: giữ giờ đang xem nếu ngày đó có, không thì mốc đầu của ngày.
                onPressed: () => w.onSelect(
                  e.value.firstWhere((i) => w.frames[i].time.hour == current.time.hour, orElse: () => e.value.first),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Dòng ô: 24 ô giờ của ngày đang xem; lớp theo ngày hay tuần thì mỗi ô một mốc.
  Widget _cells(ForecastFrame current, bool hourly) {
    final w = widget;
    final shown = [
      for (var i = 0; i < w.frames.length; i++)
        if (!hourly ||
            (w.frames[i].time.year == current.time.year &&
                w.frames[i].time.month == current.time.month &&
                w.frames[i].time.day == current.time.day))
          i,
    ];
    return SizedBox(
      height: Pending.timelineRow,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final i in shown)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _Cell(
                  key: i == w.index ? _selectedCell : null,
                  text: switch (w.layer.period) {
                    ForecastPeriod.gio => '${w.frames[i].time.hour}',
                    ForecastPeriod.ngay => '${weekdayShort(w.frames[i].time)} ${w.frames[i].time.day}',
                    ForecastPeriod.tuan => ddmm(w.frames[i].time),
                  },
                  semantic: frameLabel(w.layer.period, w.frames[i].time, w.today),
                  selected: i == w.index,
                  bar: hourly ? null : _levelColor(w.frames[i].max[w.layer.key]),
                  onPressed: () => w.onSelect(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Nút vuông 44 (phát, mở rộng) hoặc 36 (tốc độ).
class _Square extends StatelessWidget {
  const _Square({
    this.icon,
    this.text,
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.small = false,
    this.selected,
  });

  final IconData? icon;
  final String? text;
  final String label;
  final VoidCallback onPressed;
  final bool filled;
  final bool small;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? AppColors.base100 : AppColors.ink;
    final side = small ? AppSize.controlSm : AppSize.control;
    return Pressable(
      onPressed: onPressed,
      semanticLabel: label,
      selected: selected,
      builder: (context, pressed) => Container(
        width: side,
        height: side,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? (pressed ? AppColors.cham900 : AppColors.primary) : (pressed ? AppColors.cham50 : null),
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: small && !filled ? Border.all(color: AppColors.line) : null,
        ),
        child: icon != null
            ? Icon(icon, size: AppSize.icon, color: fg)
            : Text(text!, style: AppText.buttonSm.copyWith(color: fg)),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    super.key,
    required this.label,
    required this.semantic,
    required this.selected,
    required this.bar,
    required this.onPressed,
  });

  final String label;
  final String semantic;
  final bool selected;
  final Color bar;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    semanticLabel: semantic,
    selected: selected,
    minSize: Pending.timelineDayRow,
    builder: (context, pressed) => Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      margin: const EdgeInsets.only(right: AppSpace.gap),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: bar, width: AppSize.cardBar),
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: AppText.bodySm.copyWith(
          color: selected ? AppColors.primary : AppColors.ink2,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    ),
  );
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.text,
    required this.semantic,
    required this.selected,
    required this.onPressed,
    this.bar,
  });

  final String text;
  final String semantic;
  final bool selected;
  final Color? bar;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    semanticLabel: semantic,
    selected: selected,
    builder: (context, pressed) => Container(
      constraints: const BoxConstraints(minWidth: AppSize.touch - 4, minHeight: AppSize.touch - 4),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.gap),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? AppColors.primary : (pressed ? AppColors.cham50 : AppColors.base200),
        borderRadius: BorderRadius.circular(AppRadius.badge),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, style: AppText.chip.copyWith(color: selected ? AppColors.base100 : AppColors.ink)),
          // Lớp theo ngày, tuần: vạch màu theo mức cao nhất của mốc, như dòng ngày.
          if (bar != null)
            Container(
              width: AppSize.icon,
              height: AppSize.cardBar,
              decoration: BoxDecoration(color: bar, borderRadius: BorderRadius.circular(AppSize.cardBar)),
            ),
        ],
      ),
    ),
  );
}
