import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../warnings/domain/warning.dart';

/// Giá trị lớn nhất kèm nơi đo: "38,5 mm · Nà Mò".
class PeakValue {
  const PeakValue(this.value, this.place);

  final double value;
  final String place;
}

/// Thẻ "Tình hình hôm nay" (`tinh_hinh` của `/api/trang-chu`).
class TodaySituation {
  TodaySituation.fromJson(Json j, {required this.updatedAt})
    : landslide = parseCap((j['cap']! as Json)['sat_lo']),
      flood = parseCap((j['cap']! as Json)['ngap']),
      rain = j['rain'] is Json
          ? PeakValue(((j['rain']! as Json)['mm']! as num).toDouble(), (j['rain']! as Json)['ten']! as String)
          : null,
      gust = j['gust'] is Json
          ? PeakValue(((j['gust']! as Json)['kmh']! as num).toDouble(), (j['gust']! as Json)['ten']! as String)
          : null,
      riskPoints = (j['risk'] as Json?)?['so_diem'] as int?,
      riskHamlets = (j['risk'] as Json?)?['so_thon'] as int?;

  /// Cấp đánh giá sạt lở, ngập của xã.
  final CapLevel landslide;
  final CapLevel flood;

  /// Cấp của thẻ: cấp cao nhất trong `cap`.
  CapLevel get level => landslide.number >= flood.number ? landslide : flood;

  /// Câu tình hình, app tự ghép từ loại và cấp: "Sạt lở: Nguy cơ cao", "Sạt lở, ngập: Theo dõi".
  String get headline {
    if (level == CapLevel.c0) return 'Bình thường, chưa có nguy cơ sạt lở, ngập';
    final kinds = [if (landslide == level) 'Sạt lở', if (flood == level) 'ngập'];
    final text = kinds.join(', ');
    return '${text.replaceRange(0, 1, text[0].toUpperCase())}: ${level.name}';
  }

  /// Mưa 24 giờ lớn nhất, tính cả mưa vừa qua và dự báo 24 giờ tới (mm). Null thì ẩn ô.
  final PeakValue? rain;

  /// Gió giật mạnh nhất trong 24 giờ tới (km/h). Null thì ẩn ô.
  final PeakValue? gust;

  /// Số điểm nguy cơ ở các khu vực đang có cấp cảnh báo, và số thôn của các khu vực đó. Null khi không khu vực nào có cấp.
  final int? riskPoints;
  final int? riskHamlets;

  /// Giờ đánh giá (`danh_gia_luc`).
  final DateTime updatedAt;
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

/// `GET /api/trang-chu`. Tin mới lấy từ trang đầu `/api/tin-tuc`.
class HomeData {
  HomeData.fromJson(Json j)
    : warnings = [
        for (final w in parseList(j['canh_bao'], Warning.fromJson))
          if (w.status == WarningStatus.active) w,
      ],
      situation = TodaySituation.fromJson(j['tinh_hinh']! as Json, updatedAt: parseTime(j['danh_gia_luc'])),
      serverNow = parseTimeOrNull(j['bay_gio']);

  /// Bản tin đang hiệu lực, thứ tự của máy chủ (cấp cao trước). Bản chưa tới giờ hiệu lực không vào dải cảnh báo.
  final List<Warning> warnings;
  final TodaySituation situation;

  /// Giờ máy chủ lúc trả lời (`bay_gio`): giờ "dữ liệu lúc" khi mất mạng.
  final DateTime? serverNow;
}
