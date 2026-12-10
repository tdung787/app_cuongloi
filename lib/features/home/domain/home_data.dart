import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../warnings/domain/warning.dart';

/// Giá trị lớn nhất kèm nơi đo: "0,4 mm · Khu vực 3".
class PeakValue {
  PeakValue.fromJson(Json j) : value = (j['gia_tri']! as num).toDouble(), place = j['khu_vuc']! as String;

  final double value;
  final String place;
}

/// Thẻ "Tình hình hôm nay".
class TodaySituation {
  TodaySituation.fromJson(Json j)
    : level = parseCap(j['cap']),
      headline = j['tieu_de']! as String,
      maxRain24h = PeakValue.fromJson(j['mua_lon_nhat_24h']! as Json),
      maxGust = PeakValue.fromJson(j['gio_giat_manh_nhat']! as Json),
      riskPoints = j['so_diem_nguy_co']! as int,
      updatedAt = parseTime(j['cap_nhat_luc']);

  final CapLevel level;
  final String headline;

  /// mm.
  final PeakValue maxRain24h;

  /// km/h.
  final PeakValue maxGust;

  /// Số điểm nguy cơ sạt lở và lũ quét.
  final int riskPoints;
  final DateTime updatedAt;
}

class QuickLink {
  QuickLink.fromJson(Json j)
    : name = j['ten']! as String,
      description = j['mo_ta']! as String,
      url = Uri.parse(j['url']! as String);

  final String name;
  final String description;
  final Uri url;
}

/// `GET /api/trang-chu`. Tin mới lấy từ trang đầu `/api/tin-tuc`.
class HomeData {
  HomeData.fromJson(Json j)
    : warnings = parseList(j['canh_bao'], Warning.fromJson),
      situation = TodaySituation.fromJson(j['tinh_hinh']! as Json),
      links = parseList(j['lien_ket_nhanh'], QuickLink.fromJson);

  /// Bản tin đang hiệu lực.
  final List<Warning> warnings;
  final TodaySituation situation;
  final List<QuickLink> links;
}
