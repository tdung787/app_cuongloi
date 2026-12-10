import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../../core/widgets/pressable.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/catalog.dart';
import '../../map/data/map_repository.dart';
import '../../map/data/shelter_repository.dart';
import '../../map/domain/risk.dart';
import '../../map/domain/shelters.dart';
import '../../../core/location/location_service.dart';

/// Bản đồ thu nhỏ cao 220: chỉ là ảnh xem trước, chạm vào thì mở tab Bản đồ.
/// Vẽ từ lớp đã lưu (ranh giới xã, xóm, điểm sạt lở, điểm ngập, khu sơ tán) nên xem được cả khi mất mạng,
/// không tốn lượt tải Google Maps. Đã biết vị trí thì khung nhìn bao người dùng và khu sơ tán gần nhất,
/// bán kính tối thiểu 1,5 km; chưa biết thì xem cả xã.
class MiniMap extends ConsumerWidget {
  const MiniMap({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final border = ref.watch(layerGeojsonProvider('ranh-gioi')).value?.data;
    final hamlets = ref.watch(layerGeojsonProvider('xom')).value?.data;
    final landslide = ref.watch(layerGeojsonProvider('diem-sat-lo')).value?.data;
    final flood = ref.watch(layerGeojsonProvider('diem-ngap')).value?.data;
    // Tên xóm theo danh mục (lớp bản đồ hiện còn tên mẫu).
    final names = {for (final h in ref.watch(catalogProvider).value?.data.hamlets ?? const <Hamlet>[]) h.id: h.name};
    final location = ref.watch(userLocationProvider).value;
    final me = location is LocationFound ? location.position : null;
    final nearest = me == null ? null : ref.watch(nearestShelterProvider).value?.shelter;

    return Pressable(
      onPressed: onOpen,
      radius: AppRadius.card,
      semanticLabel: 'Mở bản đồ nguy cơ',
      builder: (context, pressed) => ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          height: AppSize.miniMap,
          decoration: BoxDecoration(
            color: AppColors.mapLand,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Stack(
            children: [
              if (border != null)
                Positioned.fill(
                  child: CustomPaint(painter: _MiniMapPainter(border, hamlets, landslide, flood, names, me, nearest)),
                ),
              Positioned(
                left: AppSpace.cardGap,
                bottom: AppSpace.cardGap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.cardGap, vertical: AppSpace.gap),
                  decoration: BoxDecoration(
                    color: pressed ? AppColors.cham50 : AppColors.base100,
                    borderRadius: BorderRadius.circular(AppSize.touch),
                    boxShadow: AppShadow.soft,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.map, size: AppSize.iconInButton, color: AppColors.primary),
                      const SizedBox(width: AppSpace.gap),
                      Text('Mở bản đồ nguy cơ', style: AppText.buttonSm.copyWith(color: AppColors.primary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _Ring = List<Offset>; // kinh độ, vĩ độ

/// Vòng của vùng; xóm chưa vẽ ranh giới (geometry null) thì rỗng.
List<_Ring> _rings(Json? geometry) {
  if (geometry == null) return const [];
  List<Offset> ring(List r) => [
    for (final p in r) Offset(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()),
  ];
  final c = geometry['coordinates']! as List;
  return switch (geometry['type']) {
    'Polygon' => [for (final r in c) ring(r as List)],
    'MultiPolygon' => [
      for (final poly in c)
        for (final r in poly as List) ring(r as List),
    ],
    _ => const [],
  };
}

class _MiniMapPainter extends CustomPainter {
  _MiniMapPainter(this.border, this.hamlets, this.landslide, this.flood, this.names, this.me, this.nearest);

  final Json border;
  final Json? hamlets;
  final Json? landslide;
  final Json? flood;
  final Map<int, String> names;
  final LatLon? me;
  final Shelter? nearest;

  static Iterable<Json> _features(Json? g) => ((g?['features'] as List?) ?? const []).cast<Json>();

  @override
  void paint(Canvas canvas, Size size) {
    final outline = [for (final f in _features(border)) ..._rings(f['geometry'] as Json?)];
    if (outline.isEmpty) return;

    final GeoBounds b;
    if (me case final me?) {
      b = focusBounds(
        me,
        nearest == null ? null : (lat: nearest!.lat, lon: nearest!.lon),
        minRadiusM: AppSize.mapFocusRadiusM,
      );
    } else {
      final pts = outline.expand((r) => r);
      b = (
        west: pts.map((p) => p.dx).reduce(math.min),
        south: pts.map((p) => p.dy).reduce(math.min),
        east: pts.map((p) => p.dx).reduce(math.max),
        north: pts.map((p) => p.dy).reduce(math.max),
      );
    }
    final cx = (b.west + b.east) / 2, cy = (b.south + b.north) / 2;
    final kx = math.cos(cy * math.pi / 180); // kinh độ co lại theo vĩ độ
    final sx = size.width / ((b.east - b.west) * kx), sy = size.height / (b.north - b.south);
    // Quanh vị trí: thấy trọn khung (cả hai điểm). Cả xã: phủ kín khung, cắt bớt mép như ảnh xem trước.
    final scale = me != null ? math.min(sx, sy) : math.max(sx, sy);
    Offset project(Offset p) =>
        Offset(size.width / 2 + (p.dx - cx) * kx * scale, size.height / 2 - (p.dy - cy) * scale);
    Path path(_Ring r) => Path()..addPolygon([for (final p in r) project(p)], true);

    canvas.clipRect(Offset.zero & size);
    final labels = <(TextPainter, Offset)>[];
    for (final f in _features(hamlets)) {
      final rings = _rings(f['geometry'] as Json?);
      if (rings.isEmpty) continue;
      final props = f['properties']! as Json;
      final label = _label(names[props['id']] ?? props['ten'] as String? ?? '');
      final main = rings.reduce((a, b) => a.length >= b.length ? a : b);
      final box = path(main).getBounds();
      // Vòng nhỏ hơn nhãn chỉ thành khung quanh chữ (lớp xóm còn vùng mẫu tí hon): không vẽ.
      if (box.width >= label.width * 2 && box.height >= label.height * 3) {
        for (final r in rings) {
          _dashed(canvas, path(r), AppColors.mapHamlet.withValues(alpha: 0.6), 1, 4, 4);
        }
      }
      labels.add((label, box.center));
    }
    for (final r in outline) {
      _dashed(canvas, path(r), AppColors.mapCommuneBorder, 2, 10, 6);
    }
    for (final (tp, at) in labels) {
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }

    final d = me != null ? AppSize.mapPoint : AppSize.mapPointOverview;
    for (final (layer, triangle) in [(flood, true), (landslide, false)]) {
      for (final f in _features(layer)) {
        final g = f['geometry'] as Json?;
        if (g?['type'] != 'Point') continue;
        final c = g!['coordinates']! as List;
        final p = project(Offset((c[0] as num).toDouble(), (c[1] as num).toDouble()));
        if (!(Offset.zero & size).inflate(d).contains(p)) continue;
        final style = Pending.pointRisk[riskLabel((f['properties'] as Json?)?['muc_do_nguy_co'])]!;
        _point(canvas, p, d, style.color, hollow: style.hollow, triangle: triangle);
      }
    }
    if (me case final me?) {
      final p = project(Offset(me.lon, me.lat));
      canvas.drawCircle(p, AppSize.mapUserHalo, Paint()..color = AppColors.mapUser.withValues(alpha: 0.15));
      canvas.drawCircle(p, AppSize.mapUserDot + 2, Paint()..color = AppColors.base100);
      canvas.drawCircle(p, AppSize.mapUserDot, Paint()..color = AppColors.mapUser);
    }
    if (nearest case final s?) _pin(canvas, project(Offset(s.lon, s.lat)));
  }

  /// Chấm điểm theo đặc tả: sạt lở hình tròn, điểm ngập tam giác; viền trắng ngoài; mức Thấp là chấm rỗng.
  void _point(Canvas canvas, Offset at, double d, Color color, {required bool hollow, required bool triangle}) {
    Path shape(double size) {
      if (!triangle) return Path()..addOval(Rect.fromCircle(center: at, radius: size / 2));
      final h = size * math.sqrt(3) / 2;
      return Path()
        ..moveTo(at.dx, at.dy - h * 2 / 3)
        ..lineTo(at.dx + size / 2, at.dy + h / 3)
        ..lineTo(at.dx - size / 2, at.dy + h / 3)
        ..close();
    }

    canvas.drawPath(shape(d + AppSize.mapPointRing * 2), Paint()..color = AppColors.base100);
    canvas.drawPath(shape(d), Paint()..color = color);
    if (hollow) canvas.drawPath(shape(d - AppSize.mapPointHollow * 2), Paint()..color = AppColors.base100);
  }

  /// Ghim khu sơ tán gần nhất: ô xanh lá có icon lều.
  void _pin(Canvas canvas, Offset at) {
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(center: at, width: AppSize.mapPin, height: AppSize.mapPin),
      const Radius.circular(AppRadius.badge),
    );
    canvas.drawRRect(box.inflate(1.5), Paint()..color = AppColors.base100);
    canvas.drawRRect(box, Paint()..color = AppColors.la700);
    final icon = LucideIcons.tent;
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: AppSize.iconInButton,
          color: AppColors.base100,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  void _dashed(Canvas canvas, Path path, Color color, double width, double on, double off) {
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

  TextPainter _label(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: AppText.caption.copyWith(color: AppColors.ink2, fontWeight: FontWeight.w600),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();

  @override
  bool shouldRepaint(_MiniMapPainter old) =>
      old.border != border ||
      old.hamlets != hamlets ||
      old.landslide != landslide ||
      old.flood != flood ||
      old.names != names ||
      old.me != me ||
      old.nearest != nearest;
}
