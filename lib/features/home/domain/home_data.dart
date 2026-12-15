import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../warnings/domain/warning.dart';

/// Giá trị lớn nhất kèm nơi đo: "38,5 mm · Nà Mò".
class PeakValue {
  const PeakValue(this.value, this.place);

  final double value;
  final String? place;
}

/// Thẻ "Tình hình hôm nay" (`tinh_hinh` của `/api/trang-chu`).
class TodaySituation {
  /// [j] null: máy chủ không gửi `tinh_hinh`, thẻ chỉ còn ô khu sơ tán.
  TodaySituation.fromJson(Json? j, {required this.updatedAt})
    : landslide = parseCap(jsonOf(j?['cap'])?['sat_lo']),
      flood = parseCap(jsonOf(j?['cap'])?['ngap']),
      rain = _peak(j?['rain'], 'mm'),
      gust = _peak(j?['gust'], 'kmh'),
      riskPoints = intOf(jsonOf(j?['risk'])?['so_diem']),
      riskHamlets = intOf(jsonOf(j?['risk'])?['so_thon']);

  static PeakValue? _peak(Object? v, String field) {
    final value = numOf(jsonOf(v)?[field]);
    return value == null ? null : PeakValue(value, textOf((v! as Json)['ten']));
  }

  /// Cấp đánh giá sạt lở, ngập của xã. Null khi máy chủ không gửi.
  final CapLevel? landslide;
  final CapLevel? flood;

  /// Cấp của thẻ: cấp cao nhất trong `cap`. Thiếu một trong hai mà cái còn lại là cấp 0 thì null (chưa đủ để nói
  /// "Bình thường").
  CapLevel? get level {
    final (l, f) = (landslide?.number ?? 0, flood?.number ?? 0);
    if (l == 0 && f == 0 && (landslide == null || flood == null)) return null;
    return CapLevel.values[l >= f ? l : f];
  }

  /// Câu tình hình, app tự ghép, cấp đứng trước: "Nguy cơ cao: sạt lở", "Theo dõi: sạt lở, ngập". Null khi không rõ cấp.
  String? get headline {
    final level = this.level;
    if (level == null) return null;
    if (level == CapLevel.c0) return 'Bình thường, chưa có nguy cơ sạt lở, ngập';
    return '${level.name}: ${[if (landslide == level) 'sạt lở', if (flood == level) 'ngập'].join(', ')}';
  }

  /// Mưa 24 giờ lớn nhất, tính cả mưa vừa qua và dự báo 24 giờ tới (mm). Null thì ẩn ô.
  final PeakValue? rain;

  /// Gió giật mạnh nhất trong 24 giờ tới (km/h). Null thì ẩn ô.
  final PeakValue? gust;

  /// Số điểm nguy cơ ở các khu vực đang có cấp cảnh báo, và số thôn của các khu vực đó. Null khi không khu vực nào có cấp.
  final int? riskPoints;
  final int? riskHamlets;

  /// Giờ đánh giá (`danh_gia_luc`); null thì ẩn.
  final DateTime? updatedAt;
}

class QuickLink {
  const QuickLink(this.name, this.description, this.link);

  final String name;
  final String description;
  final String link;

  Uri get url => Uri.parse(link);
}

/// Liên kết nhanh: máy chủ không gửi (`lien_ket_nhanh`), app viết cứng.
const quickLinks = [
  QuickLink('VRAIN', 'Lượng mưa theo thời gian thực', 'https://vrain.vn'),
  QuickLink('Windy', 'Bản đồ gió và mưa dự báo', 'https://www.windy.com'),
  QuickLink('Khí tượng Thủy văn', 'Bản tin dự báo quốc gia', 'https://nchmf.gov.vn'),
];

/// `GET /api/trang-chu`. Cốt lõi: `canh_bao`. Tin mới lấy từ trang đầu `/api/tin-tuc`.
class HomeData {
  HomeData.fromJson(Json j)
    : warnings = [
        for (final w in parseWarnings(j['canh_bao'], 'canh_bao'))
          if (w.status == WarningStatus.active) w,
      ],
      situation = TodaySituation.fromJson(jsonOf(j['tinh_hinh']), updatedAt: timeOf(j['danh_gia_luc'])),
      serverNow = timeOf(j['bay_gio']);

  /// Bản tin đang hiệu lực, thứ tự của máy chủ (cấp cao trước). Bản chưa tới giờ hiệu lực không vào dải cảnh báo.
  final List<Warning> warnings;
  final TodaySituation situation;

  /// Giờ máy chủ lúc trả lời (`bay_gio`): giờ "dữ liệu lúc" khi mất mạng.
  final DateTime? serverNow;
}
