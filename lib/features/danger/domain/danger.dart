import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../map/domain/map_point.dart';
import '../../map/domain/shelters.dart';
import '../../warnings/domain/warning.dart';

/// Điểm nguy cơ có vị trí máy nằm trong vùng [Pending.dangerRadius] quanh nó.
typedef NearPoint = ({MapPoint point, double meters});

/// Cách báo theo bảng ở mục 19 (bản đầu: chỉ khi app đang mở).
enum DangerAlert {
  /// Trong vùng của điểm Cao, Rất cao, khu vực không có bản tin cấp 2 trở lên: chỉ dải nhắc.
  reminder,

  /// Trong khu vực có bản tin cấp 2 trở lên đang hiệu lực, loại thiên tai gắn với địa điểm (sạt lở, lũ, lũ quét):
  /// hộp báo trong app kèm âm báo, mỗi bản tin một lần trên mỗi máy. Rét, nắng nóng, hạn hán chỉ có dải cảnh báo.
  warning,

  /// Bản tin cấp 3 ở khu vực, và trong vùng của điểm cùng loại thiên tai: màn khẩn toàn màn hình.
  emergency,
}

/// Mã loại bản tin (`lop_du_bao`) gắn với địa điểm, và các loại điểm cùng loại thiên tai (mục 19).
/// Bảng ở docs/api-hop-dong.md, chờ máy chủ xác nhận; `lu_quet` chưa có trên máy chủ, ghép với cả điểm ngập và điểm sạt lở.
const warningPointKinds = {
  'sat_lo': {PointKind.landslide},
  'lu': {PointKind.flood},
  'lu_quet': {PointKind.flood, PointKind.landslide},
};

/// Bản tin của thiên tai gắn với địa điểm (bật hộp báo, màn khẩn); còn lại (rét, nắng nóng…) chỉ hiện dải cảnh báo.
bool isPlaceWarning(Warning w) => warningPointKinds.containsKey(w.mapLayer);

/// Điểm có tạo vùng nguy hiểm không (mức Cao, Rất cao).
bool isDangerPoint(MapPoint p) => p.level != null && Pending.dangerLevels.contains(p.level);

class DangerState {
  const DangerState({this.near, this.warning, this.alert});

  /// Điểm nguy hiểm gần nhất (điểm cùng loại với bản tin khi là màn khẩn).
  final NearPoint? near;

  /// Bản tin cấp cao nhất đang hiệu lực ở khu vực của máy (cấp 2 trở lên, thiên tai gắn với địa điểm).
  final Warning? warning;
  final DangerAlert? alert;

  static const none = DangerState();

  /// Cấp tô dải cảnh báo và vòng quanh chấm vị trí: cấp của điểm, nâng lên cấp bản tin nếu cùng loại thiên tai.
  CapLevel? get level {
    final point = near == null ? null : Pending.pointRiskCap[near!.point.level];
    final w = warning;
    final sameHazard =
        w != null && near != null && (warningPointKinds[w.mapLayer]?.contains(near!.point.kind) ?? false);
    final candidates = [?point, if (sameHazard || near == null) ?w?.level];
    if (candidates.isEmpty) return null;
    return candidates.reduce((a, b) => a.number >= b.number ? a : b);
  }

  /// Khoá của giới hạn [Pending.dangerRepeat] cho màn khẩn (theo điểm). Hộp báo cấp 2 thì một lần mỗi bản tin.
  String? get pointKey => alert == DangerAlert.emergency ? 'diem:${near!.point.key}' : null;
}

/// Bản tin có phủ thôn [hamletId] không. Ngoài mọi thôn của xã thì không bản tin nào phủ, kể cả bản tin toàn xã.
bool warningCovers(Warning w, int? hamletId) =>
    hamletId != null && (w.wholeCommune || w.areas.any((a) => a.id == hamletId));

/// Đánh giá vị trí [me]. [warnings]: bản tin, trạng thái do máy chủ tính (không theo đồng hồ máy).
/// [hamletId]: thôn chứa [me] theo lớp ranh giới `xom` (như nút "Dùng vị trí của tôi").
DangerState assessDanger({
  required LatLon me,
  required Iterable<MapPoint> points,
  required Iterable<Warning> warnings,
  required int? hamletId,
}) {
  final near = <NearPoint>[
    for (final p in points)
      if (isDangerPoint(p))
        if (distanceMeters(me.lat, me.lon, p.lat, p.lon) case final m when m <= Pending.dangerRadius)
          (point: p, meters: m),
  ]..sort((a, b) => a.meters.compareTo(b.meters));

  final area = [
    for (final w in warnings)
      if (w.status == WarningStatus.active && w.level.number >= 2 && isPlaceWarning(w) && warningCovers(w, hamletId)) w,
  ]..sort((a, b) => b.level.number.compareTo(a.level.number));

  for (final w in area.where((w) => w.level == CapLevel.c3)) {
    final kinds = warningPointKinds[w.mapLayer]!;
    for (final n in near) {
      if (kinds.contains(n.point.kind)) return DangerState(near: n, warning: w, alert: DangerAlert.emergency);
    }
  }
  if (area.isNotEmpty) return DangerState(near: near.firstOrNull, warning: area.first, alert: DangerAlert.warning);
  if (near.isNotEmpty) return DangerState(near: near.first, alert: DangerAlert.reminder);
  return DangerState.none;
}
