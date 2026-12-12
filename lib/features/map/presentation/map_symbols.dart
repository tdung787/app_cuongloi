import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../domain/forecast.dart';
import '../domain/map_point.dart';

// Hình vẽ dùng chung cho bản đồ Google (ảnh ghim), nền vẽ tay (khi thiếu khoá, trong test), bản đồ thu nhỏ
// trên Trang chủ, chú giải và kết quả tìm kiếm, để mọi chỗ vẽ điểm giống hệt nhau.

/// Hình ghim của điểm thuộc lớp [layer] (`Pending.pointShapes`).
String pointShapeOf(String layer) => Pending.pointShapes[layer] ?? 'circle';

/// Chấm điểm: hình theo lớp ([shape]: circle, triangle, diamond); viền trắng ngoài; mức Thấp là chấm rỗng.
void paintRiskPoint(Canvas canvas, Offset at, double d, String level, {required String shape}) {
  final style = Pending.pointRisk[level] ?? Pending.pointRisk['Chưa đánh giá']!;
  paintShape(canvas, at, d, shape, style.color, hollow: style.hollow);
}

/// Hình [shape] cỡ [d] tô [color], viền trắng ngoài; [hollow]: ruột trắng.
void paintShape(Canvas canvas, Offset at, double d, String shape, Color color, {bool hollow = false}) {
  Path path(double size) {
    switch (shape) {
      case 'triangle':
        final h = size * math.sqrt(3) / 2;
        return Path()
          ..moveTo(at.dx, at.dy - h * 2 / 3)
          ..lineTo(at.dx + size / 2, at.dy + h / 3)
          ..lineTo(at.dx - size / 2, at.dy + h / 3)
          ..close();
      case 'diamond':
        final r = size / 2 * 1.15; // hình thoi trông nhỏ hơn hình tròn cùng cỡ
        return Path()
          ..moveTo(at.dx, at.dy - r)
          ..lineTo(at.dx + r, at.dy)
          ..lineTo(at.dx, at.dy + r)
          ..lineTo(at.dx - r, at.dy)
          ..close();
      case 'square':
        return Path()..addRRect(
          RRect.fromRectAndRadius(Rect.fromCircle(center: at, radius: size / 2 * 0.9), const Radius.circular(3)),
        );
      default:
        return Path()..addOval(Rect.fromCircle(center: at, radius: size / 2));
    }
  }

  canvas.drawPath(path(d + AppSize.mapPointRing * 2), Paint()..color = AppColors.base100);
  canvas.drawPath(path(d), Paint()..color = color);
  if (hollow) canvas.drawPath(path(d - AppSize.mapPointHollow * 2), Paint()..color = AppColors.base100);
}

/// Ghim của một điểm trên bản đồ: khu sơ tán, điểm ngập (hình thoi một màu), điểm có mức nguy cơ.
void paintPoint(Canvas canvas, Offset at, double d, PointKind kind, String? level) => switch (kind) {
  PointKind.shelter => paintShelter(canvas, at, size: d + 2),
  PointKind.flood => paintShape(canvas, at, d, pointShapeOf(kind.layer), Pending.floodPointColor),
  _ => paintRiskPoint(canvas, at, d, level ?? 'Chưa đánh giá', shape: pointShapeOf(kind.layer)),
};

/// Nhãn thời tiết tại điểm đo: viên thuốc trắng viền line, icon thời tiết và nhiệt độ, tâm ở [at].
/// Trả về khung đã vẽ (để chạm).
Rect paintWeatherPin(Canvas canvas, Offset at, IconData icon, double temp) {
  final iconTp = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontSize: AppSize.chipIcon,
        color: AppColors.primary,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final textTp = TextPainter(
    text: TextSpan(
      text: '${temp.round()}°',
      style: AppText.chip.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  const padX = 6.0, gap = 3.0;
  final w = padX * 2 + iconTp.width + gap + textTp.width;
  final h = math.max(iconTp.height, textTp.height) + 6;
  final box = Rect.fromCenter(center: at, width: w, height: h);
  final r = RRect.fromRectAndRadius(box, Radius.circular(h / 2));
  canvas
    ..drawRRect(r.inflate(1), Paint()..color = AppColors.line)
    ..drawRRect(r, Paint()..color = AppColors.base100);
  iconTp.paint(canvas, Offset(box.left + padX, at.dy - iconTp.height / 2));
  textTp.paint(canvas, Offset(box.left + padX + iconTp.width + gap, at.dy - textTp.height / 2));
  iconTp.dispose();
  textTp.dispose();
  return box;
}

/// Dấu chỗ vừa chạm để xem giá trị ô lưới: vòng màu chính viền trắng.
void paintProbe(Canvas canvas, Offset at) {
  canvas.drawCircle(at, 9, Paint()..color = AppColors.base100);
  canvas.drawCircle(
    at,
    7,
    Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3,
  );
}

/// Vòng chọn quanh điểm đang mở chi tiết (ảnh 03).
void paintSelection(Canvas canvas, Offset at, double d) {
  canvas.drawCircle(at, d / 2 + 7, Paint()..color = AppColors.base100);
  canvas.drawCircle(
    at,
    d / 2 + 5,
    Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3,
  );
}

/// Khu sơ tán: ô xanh lá bo 8, viền trắng, icon lều.
void paintShelter(Canvas canvas, Offset at, {double size = AppSize.mapPin}) {
  final box = RRect.fromRectAndRadius(
    Rect.fromCenter(center: at, width: size, height: size),
    Radius.circular(size / 3),
  );
  canvas.drawRRect(box.inflate(1.5), Paint()..color = AppColors.base100);
  canvas.drawRRect(box, Paint()..color = AppColors.mapShelter);
  const icon = LucideIcons.tent;
  final tp = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontSize: size * 0.75,
        color: AppColors.base100,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  tp.dispose();
}

/// Điểm vị trí của tôi: quầng nhạt, chấm xanh viền trắng.
/// Chấm vị trí của tôi; [ring]: đang trong vùng nguy hiểm, thêm vòng màu cấp (mục 19).
void paintUser(Canvas canvas, Offset at, {Color? ring}) {
  canvas.drawCircle(at, AppSize.mapUserHalo, Paint()..color = AppColors.mapUser.withValues(alpha: 0.15));
  if (ring != null) paintUserRing(canvas, at, ring);
  canvas.drawCircle(at, AppSize.mapUserDot + 2, Paint()..color = AppColors.base100);
  canvas.drawCircle(at, AppSize.mapUserDot, Paint()..color = AppColors.mapUser);
}

/// Vòng màu cấp quanh chấm vị trí (dùng riêng làm ghim trên Google Maps, chấm xanh do Google vẽ).
void paintUserRing(Canvas canvas, Offset at, Color color) => canvas.drawCircle(
  at,
  AppSize.mapUserDot + AppSize.mapUserRing,
  Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = AppSize.mapUserRingWidth,
);

/// Vòng nguy hiểm quanh điểm (mục 19): nét đứt màu theo mức, nền cùng màu độ mờ 10%.
void paintDangerZone(Canvas canvas, Offset center, double radius, String level) {
  final color = Pending.pointRisk[level]!.color;
  canvas.drawCircle(center, radius, Paint()..color = color.withValues(alpha: AppColors.mapDangerFill));
  paintDashed(canvas, Path()..addOval(Rect.fromCircle(center: center, radius: radius)), color, 1.5, 6, 4);
}

/// Vẽ [path] bằng nét đứt.
void paintDashed(Canvas canvas, Path path, Color color, double width, double on, double off) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;
  for (final ui.PathMetric m in path.computeMetrics()) {
    for (var d = 0.0; d < m.length; d += on + off) {
      canvas.drawPath(m.extractPath(d, math.min(d + on, m.length)), paint);
    }
  }
}

/// Tên thôn: chữ caption đậm, viền trắng cho dễ đọc trên mọi nền.
TextPainter hamletLabel(String text, {bool halo = false}) => TextPainter(
  text: TextSpan(
    text: text,
    style: AppText.caption.copyWith(
      fontWeight: FontWeight.w600,
      color: halo ? null : AppColors.ink2,
      foreground: halo
          ? (Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = AppColors.base100)
          : null,
    ),
  ),
  textDirection: TextDirection.ltr,
  maxLines: 1,
)..layout();

/// Vẽ tên thôn có viền trắng, tâm tại [at].
void paintHamletLabel(Canvas canvas, String text, Offset at) {
  for (final halo in [true, false]) {
    final tp = hamletLabel(text, halo: halo);
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }
}

/// Tô các ô lưới theo mức của [layer]. [project] đổi (kinh độ, vĩ độ) sang điểm ảnh.
/// Gom ô cùng màu vào một Path: vài lệnh vẽ thay cho 11 nghìn lệnh, không có khe giữa hai ô cùng màu.
void paintGrid(
  Canvas canvas,
  ForecastGrid grid,
  Int32List values,
  ForecastLayer layer,
  Offset Function(double lon, double lat) project,
) {
  if (values.length != grid.length) return; // lưới đã đổi phiên bản, chờ tệp giá trị mới
  final paths = <Color, Path>{};
  final c = grid.corners;
  for (var i = 0; i < grid.length; i++) {
    final v = values[i];
    if (v == noValue) continue;
    final level = layer.levelOf(v / layer.scale);
    if (level == null) continue;
    final path = paths.putIfAbsent(level.color, Path.new);
    final o = i * 8;
    path.addPolygon([
      for (var k = 0; k < 4; k++) project(grid.west + c[o + k * 2], grid.south + c[o + k * 2 + 1]),
    ], true);
  }
  for (final e in paths.entries) {
    canvas.drawPath(
      e.value,
      Paint()
        ..color = e.key
        ..isAntiAlias = false,
    );
  }
}

/// Ảnh PNG cỡ [size] điểm vẽ bằng [paint], độ nét [dpr] (ghim và nhãn trên bản đồ Google).
Future<Uint8List> renderPng(Size size, double dpr, void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(dpr);
  paint(canvas);
  final image = await recorder.endRecording().toImage((size.width * dpr).ceil(), (size.height * dpr).ceil());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Ô vuông chứa hình của một điểm (chú giải, kết quả tìm kiếm).
class PointSymbol extends StatelessWidget {
  const PointSymbol({super.key, required this.kind, this.level, this.size = AppSize.mapPoint});

  final PointKind kind;
  final String? level;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size + 6), painter: _SymbolPainter(kind, level, size)),
  );
}

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter(this.kind, this.level, this.d);

  final PointKind kind;
  final String? level;
  final double d;

  @override
  void paint(Canvas canvas, Size size) {
    paintPoint(canvas, size.center(Offset.zero), d, kind, level);
  }

  @override
  bool shouldRepaint(_SymbolPainter old) => old.kind != kind || old.level != level || old.d != d;
}
