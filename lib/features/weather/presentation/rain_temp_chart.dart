import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../domain/weather.dart';
import '../domain/weather_text.dart';

/// Biểu đồ cột mưa và đường nhiệt độ. Chạm và kéo để xem từng giờ. Không có lượng mưa hoặc nhiệt độ ở giờ nào thì
/// ẩn hẳn cột, trục và chú giải của phần đó.
class RainTempChart extends StatefulWidget {
  const RainTempChart({super.key, required this.hours, required this.source});

  final List<WeatherHour> hours;
  final String source;

  @override
  State<RainTempChart> createState() => _RainTempChartState();
}

class _RainTempChartState extends State<RainTempChart> {
  /// Giờ đang chọn; mới mở thì là giờ hiện tại (giờ đầu tiên của [RainTempChart.hours]).
  int _selected = 0;

  @override
  void didUpdateWidget(RainTempChart old) {
    super.didUpdateWidget(old);
    if (old.hours.length != widget.hours.length) _selected = 0;
  }

  void _pick(Offset local, double width) {
    final plot = _ChartPainter.plotRect(Size(width, AppSize.chart));
    final i = ((local.dx - plot.left) / plot.width * widget.hours.length).floor();
    setState(() => _selected = i.clamp(0, widget.hours.length - 1));
  }

  String _summary() {
    final h = widget.hours;
    final rainy = h.where((x) => x.rain != null);
    final temps = h.map((x) => x.temp).nonNulls;
    return 'Biểu đồ ${h.length} giờ tới: ${[if (rainy.isNotEmpty)
      if (rainy.reduce((a, b) => b.rain! > a.rain! ? b : a) case final w) w.rain == 0 ? 'không mưa' : 'mưa nhiều nhất ${fmtMm(w.rain!)} lúc ${hhmm(w.time)}', if (temps.isNotEmpty) 'nhiệt độ từ ${fmtTemp(temps.reduce(math.min))} đến ${fmtTemp(temps.reduce(math.max))}'].join('; ')}.';
  }

  @override
  Widget build(BuildContext context) {
    final sel = widget.hours.isEmpty ? null : widget.hours[_selected.clamp(0, widget.hours.length - 1)];
    final scaler = MediaQuery.textScalerOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Ô số liệu giờ đang chọn; giữ chỗ để biểu đồ không nhảy.
        Visibility(
          visible: sel != null,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.gap, vertical: AppSpace.xs / 2),
            decoration: BoxDecoration(
              color: AppColors.cham950,
              borderRadius: BorderRadius.circular(AppRadius.badge / 2),
            ),
            child: Text(
              sel == null
                  ? ' '
                  : [
                      hhmm(sel.time),
                      if (sel.rain case final r?) fmtMm(r),
                      if (sel.temp case final t?) fmtTemp(t),
                    ].join(' · '),
              style: AppText.caption.copyWith(color: AppColors.base100, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.gap),
        Semantics(
          label: _summary(),
          child: LayoutBuilder(
            builder: (context, c) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _pick(d.localPosition, c.maxWidth),
              onHorizontalDragStart: (d) => _pick(d.localPosition, c.maxWidth),
              onHorizontalDragUpdate: (d) => _pick(d.localPosition, c.maxWidth),
              child: CustomPaint(
                size: Size(c.maxWidth, AppSize.chart),
                painter: _ChartPainter(widget.hours, _selected, scaler),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.gap),
        Wrap(
          spacing: AppSpace.cardGap,
          runSpacing: AppSpace.xs,
          children: [
            if (widget.hours.any((h) => h.rain != null)) ...const [
              _Legend(color: AppColors.chartRain, label: 'Mưa (mm)'),
              _Legend(color: AppColors.chartRainPeak, label: 'Từ 5 mm/giờ'),
            ],
            if (widget.hours.any((h) => h.temp != null))
              const _Legend(color: AppColors.chartTemp, label: 'Nhiệt độ', line: true),
          ],
        ),
        const SizedBox(height: AppSpace.gap),
        Text(
          'Chạm và kéo trên biểu đồ để xem từng giờ. Nguồn: ${widget.source.replaceFirst('Dữ liệu thời tiết: ', '')}.',
          style: AppText.caption.copyWith(color: AppColors.muted),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.line = false});

  final Color color;
  final String label;
  final bool line;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: AppSpace.cardGap, height: line ? 2 : AppSpace.cardGap, color: color),
      const SizedBox(width: AppSpace.xs),
      Text(label, style: AppText.caption.copyWith(color: AppColors.ink2)),
    ],
  );
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.hours, this.selected, this.scaler);

  final List<WeatherHour> hours;
  final int? selected;
  final TextScaler scaler;

  static const _axisLeft = 28.0;
  static const _axisRight = 32.0;
  static const _axisBottom = 20.0;
  static const _top = 8.0;

  static Rect plotRect(Size s) => Rect.fromLTRB(_axisLeft, _top, s.width - _axisRight, s.height - _axisBottom);

  void _label(Canvas canvas, String text, Offset at, Color color, {double alignX = 0, double alignY = 0.5}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: AppText.caption.copyWith(color: color),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler.clamp(maxScaleFactor: 1.3), // nhãn trục không được tràn khung
    )..layout();
    tp.paint(canvas, at - Offset(tp.width * alignX, tp.height * alignY));
    tp.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (hours.isEmpty) return;
    final plot = plotRect(size);
    final n = hours.length;
    final slot = plot.width / n;

    final rains = hours.map((h) => h.rain).nonNulls;
    final maxRain = rains.fold(0.0, math.max);
    final rainTop = maxRain <= 1 ? 1.0 : maxRain.ceilToDouble();
    final temps = hours.map((h) => h.temp).nonNulls;
    var lo = temps.isEmpty ? 0 : temps.reduce(math.min).floor() - 1;
    var hi = temps.isEmpty ? 2 : temps.reduce(math.max).ceil() + 1;
    if ((hi - lo).isOdd) hi++;
    final mid = (lo + hi) ~/ 2;

    double yRain(double v) => plot.bottom - v / rainTop * plot.height;
    double yTemp(double t) => plot.bottom - (t - lo) / (hi - lo) * plot.height;
    double x(int i) => plot.left + slot * (i + 0.5);

    // Trục: mưa bên trái, nhiệt độ bên phải.
    for (final v in [
      if (rains.isNotEmpty) ...[0.0, rainTop / 2, rainTop],
    ]) {
      _label(
        canvas,
        v == 0 ? '0' : v.toStringAsFixed(1).replaceAll('.', ','),
        Offset(plot.left - 6, yRain(v)),
        AppColors.muted,
        alignX: 1,
      );
    }
    for (final t in [
      if (temps.isNotEmpty) ...[lo, mid, hi],
    ]) {
      _label(canvas, '$t°', Offset(plot.right + 6, yTemp(t.toDouble())), AppColors.chartTemp);
    }
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, Paint()..color = AppColors.line);

    // Cột mưa.
    final barW = math.max(slot * 0.6, 1.0);
    for (var i = 0; i < n; i++) {
      final r = hours[i].rain;
      if (r == null || r <= 0) continue;
      final paint = Paint()..color = r >= heavyRainMm ? AppColors.chartRainPeak : AppColors.chartRain;
      canvas.drawRect(Rect.fromLTRB(x(i) - barW / 2, yRain(math.min(r, rainTop)), x(i) + barW / 2, plot.bottom), paint);
    }

    // Đường nhiệt độ, đứt ở giờ thiếu số liệu.
    final path = Path();
    var pen = false;
    for (var i = 0; i < n; i++) {
      final t = hours[i].temp;
      if (t != null) pen ? path.lineTo(x(i), yTemp(t)) : path.moveTo(x(i), yTemp(t));
      pen = t != null;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.chartTemp
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    // Nhãn giờ.
    final step = n <= 24 ? 6 : (n <= 48 ? 12 : 24);
    for (var i = 0; i < n; i += step) {
      final t = hours[i].time;
      _label(
        canvas,
        n > 48 ? '${weekdayShort(t)} ${hhmm(t)}' : hhmm(t),
        Offset(x(i), plot.bottom + 4),
        AppColors.muted,
        alignX: 0.5,
        alignY: 0,
      );
    }

    // Giờ đang chọn.
    if (selected != null) {
      final sx = x(selected!);
      canvas.drawLine(
        Offset(sx, plot.top),
        Offset(sx, plot.bottom),
        Paint()
          ..color = AppColors.ink
          ..strokeWidth = 1,
      );
      final t = hours[selected!].temp;
      if (t == null) return;
      final p = Offset(sx, yTemp(t));
      canvas.drawCircle(p, 4, Paint()..color = AppColors.base100);
      canvas.drawCircle(
        p,
        4,
        Paint()
          ..color = AppColors.chartTemp
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.hours != hours || old.selected != selected || old.scaler != scaler;
}
