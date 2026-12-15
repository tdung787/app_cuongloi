import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/text.dart';
import '../../map/domain/map_point.dart';
import '../../map/domain/shelters.dart';
import '../../warnings/domain/warning.dart';

/// Điểm nguy cơ có vị trí máy nằm trong vùng [Pending.dangerRadius] quanh nó.
typedef NearPoint = ({MapPoint point, double meters});

/// Cách báo theo bảng ở mục 19 (bản đầu: chỉ khi app đang mở).
enum DangerAlert {
  /// Trong vùng của điểm Cao, Rất cao, khu vực không có bản tin cấp 2 trở lên: chỉ dải nhắc.
  reminder,

  /// Trong khu vực có bản tin cấp 2 trở lên đang hiệu lực, loại thiên tai gắn với địa điểm (sạt lở, lũ, lũ quét),
  /// hoặc trong vùng của điểm có bản tin cấp 2 cùng loại thiên tai ([pointWarning]): hộp báo
  /// trong app kèm âm báo, mỗi bản tin một lần trên mỗi máy. Rét, nắng nóng, hạn hán chỉ có dải cảnh báo.
  /// Bản tin cấp 3 không rõ loại ở khu vực của máy cũng chỉ bật hộp báo ([isUnknownSevere]).
  warning,

  /// Trong vùng của điểm có bản tin cấp 3 cùng loại thiên tai ([pointWarning]): màn khẩn toàn màn hình.
  emergency,
}

/// Loại bản tin gắn với địa điểm và các loại điểm cùng loại thiên tai (mục 19; docs/doi-chieu-api.md):
/// `sat_lo` với điểm sạt lở; `ngap` (ngập, lũ quét) với điểm ngập, điểm lũ quét và điểm sạt lở. `chung` không có.
const warningPointKinds = {
  WarningKind.landslide: {PointKind.landslide},
  WarningKind.flood: {PointKind.flood, PointKind.flashFlood, PointKind.landslide},
};

/// Bản tin của thiên tai gắn với địa điểm (bật hộp báo, màn khẩn); cảnh báo chung (rét, nắng nóng…) chỉ hiện dải.
bool isPlaceWarning(Warning w) => warningPointKinds.containsKey(w.kind);

/// Bản tin cấp 3 thiếu hoặc sai `loai`: không ghép được với điểm nào nên không bật màn khẩn, nhưng vẫn bật hộp báo.
bool isUnknownSevere(Warning w) => !w.kindKnown && w.level == CapLevel.c3;

/// Bán kính vùng nguy hiểm của điểm, mét; null khi điểm không tạo vùng. Điểm có mức: Cao, Rất cao. Điểm ngập chưa có
/// mức: chỉ khi [severe] (có bản tin cấp 3, xem [pointWarning]).
double? dangerRadiusOf(MapPoint p, {required bool severe}) {
  if (p.level case final level?) return Pending.dangerLevels.contains(level) ? Pending.dangerRadius : null;
  return severe && p.kind == PointKind.flood ? Pending.floodDangerRadius : null;
}

/// Tiêu đề hộp báo và màn khẩn khi [DangerState.nearbyOnly].
const nearbyAlertTitle = 'Bạn đang ở gần vùng cảnh báo';

/// Tiêu đề hộp báo của bản tin [isUnknownSevere].
const unknownSevereTitle = 'Cảnh báo thiên tai cấp 3';

class DangerState {
  const DangerState({this.near, this.warning, this.alert, this.nearbyOnly = false, this.dialogs = const []});

  /// Điểm nguy hiểm gần nhất (điểm cùng loại với bản tin khi là màn khẩn).
  final NearPoint? near;

  /// Màn khẩn: bản tin cấp 3 của điểm [near]. Hộp báo: bản tin cấp cao nhất ở thôn của máy hoặc của điểm gần
  /// máy (cấp 2 trở lên, thiên tai gắn với địa điểm).
  final Warning? warning;
  final DangerAlert? alert;

  /// [warning] chỉ khớp qua thôn của điểm: máy không nằm trong thôn có bản tin. Tiêu đề là [nearbyAlertTitle].
  final bool nearbyOnly;

  /// Mọi bản tin cần bật hộp báo, cấp cao trước ([warning] là bản đầu). Bản đầu đã báo rồi thì tới bản sau.
  final List<({Warning warning, bool nearbyOnly})> dialogs;

  static const none = DangerState();

  /// Cấp tô dải cảnh báo và vòng quanh chấm vị trí: cấp của điểm, nâng lên cấp bản tin nếu cùng loại thiên tai.
  CapLevel? get level {
    final point = near == null ? null : Pending.pointRiskCap[near!.point.level];
    final w = warning;
    final sameHazard = w != null && near != null && (warningPointKinds[w.kind]?.contains(near!.point.kind) ?? false);
    final candidates = [?point, if (sameHazard || near == null) ?w?.level];
    if (candidates.isEmpty) return null;
    return candidates.reduce((a, b) => a.number >= b.number ? a : b);
  }

  /// Khoá của giới hạn [Pending.dangerRepeat] cho màn khẩn (theo điểm). Hộp báo cấp 2 thì một lần mỗi bản tin.
  String? get pointKey => alert == DangerAlert.emergency ? 'diem:${near!.point.key}' : null;
}

/// Bản tin có phủ thôn [area] không (`khu_vuc` là tên thôn, so theo [sameHamlet]; rỗng là toàn xã).
/// Ngoài xã ([area] null) thì không bản tin nào phủ, kể cả bản tin toàn xã.
bool warningCovers(Warning w, String? area) =>
    area != null && (w.wholeCommune || w.areas.any((a) => sameHamlet(a, area)));

/// Bản tin cấp [level] đang hiệu lực, cùng loại thiên tai với điểm [p], ở thôn chứa vị trí máy ([area]) hoặc thôn
/// chứa điểm ([pointArea]). Bản tin toàn xã áp cho mọi điểm.
Warning? pointWarning(
  MapPoint p,
  Iterable<Warning> warnings, {
  required CapLevel level,
  required String? area,
  required String? pointArea,
}) => warnings
    .where(
      (w) =>
          w.status == WarningStatus.active &&
          w.level == level &&
          (warningPointKinds[w.kind]?.contains(p.kind) ?? false) &&
          (w.wholeCommune || warningCovers(w, area) || warningCovers(w, pointArea)),
    )
    .firstOrNull;

/// Đánh giá vị trí [me]. [warnings]: bản tin, trạng thái do máy chủ tính (không theo đồng hồ máy).
/// [area]: thôn của [me] ([areaAt]); null khi ngoài xã. [pointAreas]: thôn của từng điểm (khoá [MapPoint.key]).
DangerState assessDanger({
  required LatLon me,
  required Iterable<MapPoint> points,
  required Iterable<Warning> warnings,
  required String? area,
  required Map<String, String> pointAreas,
}) {
  final near = <({NearPoint at, Warning? severe})>[];
  final nearCap2 = <Warning>[];
  for (final p in points) {
    final pointArea = pointAreas[p.key];
    final severe = pointWarning(p, warnings, level: CapLevel.c3, area: area, pointArea: pointArea);
    final cap2 = pointWarning(p, warnings, level: CapLevel.c2, area: area, pointArea: pointArea);
    final radius = dangerRadiusOf(p, severe: severe != null || cap2 != null);
    if (radius == null) continue;
    final m = distanceMeters(me.lat, me.lon, p.lat, p.lon);
    if (m > radius) continue;
    if (cap2 != null) nearCap2.add(cap2);
    // Điểm ngập chưa có mức mà chỉ có bản tin cấp 2: bật hộp báo, không thành điểm nguy hiểm (không dải nhắc).
    if (dangerRadiusOf(p, severe: severe != null) != null) near.add((at: (point: p, meters: m), severe: severe));
  }
  near.sort((a, b) => a.at.meters.compareTo(b.at.meters));
  for (final n in near) {
    if (n.severe case final w?) {
      return DangerState(near: n.at, warning: w, alert: DangerAlert.emergency, nearbyOnly: !warningCovers(w, area));
    }
  }

  // Cùng cấp thì bản tin của điểm gần máy đứng trước: bản tin của thôn có thể đã báo từ trước.
  final here = [
    ...nearCap2,
    for (final w in warnings)
      if (w.status == WarningStatus.active &&
          w.level.number >= 2 &&
          (isPlaceWarning(w) || isUnknownSevere(w)) &&
          warningCovers(w, area))
        w,
  ]..sort((a, b) => b.level.number.compareTo(a.level.number));
  final nearest = near.firstOrNull?.at;
  if (here.firstOrNull case final w?) {
    final dialogs = [for (final w in here) (warning: w, nearbyOnly: !warningCovers(w, area))];
    return DangerState(
      near: nearest,
      warning: w,
      alert: DangerAlert.warning,
      nearbyOnly: dialogs.first.nearbyOnly,
      dialogs: dialogs,
    );
  }
  if (nearest != null) return DangerState(near: nearest, alert: DangerAlert.reminder);
  return DangerState.none;
}
