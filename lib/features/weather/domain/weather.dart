import '../../../core/utils/text.dart';
import '../../../core/utils/json.dart';

/// Một điểm thời tiết của `/api/thoi-tiet`. Tên bỏ phần toạ độ: "Khu vực 1 (22.368, 106.185)" → "Khu vực 1".
class WeatherPoint {
  WeatherPoint.fromJson(Json j) : id = j['id']! as int, name = areaName(j['ten']! as String);

  final int id;
  final String name;
}

DateTime _unix(Object? s) => DateTime.fromMillisecondsSinceEpoch((s! as num).toInt() * 1000);

double _d(Object? v) => (v! as num).toDouble();

class WeatherHour {
  WeatherHour.fromJson(Json j)
    : time = _unix(j['t']),
      temp = _d(j['nhiet_do']),
      humidity = (j['do_am']! as num).round(),
      rain = _d(j['luong_mua']),
      rainChance = (j['xac_suat_mua'] as num?)?.round(),
      code = (j['ma_thoi_tiet']! as num).toInt(),
      wind = _d(j['toc_do_gio']),
      windFrom = (j['huong_gio']! as num).toDouble(),
      forecast = j['la_du_bao'] as bool? ?? false;

  final DateTime time;
  final double temp;
  final int humidity;

  /// mm trong giờ.
  final double rain;
  final int? rainChance;

  /// Mã thời tiết WMO (Open-Meteo).
  final int code;

  /// km/h.
  final double wind;

  /// Hướng gió thổi tới từ đó, độ (0 là Bắc).
  final double windFrom;
  final bool forecast;
}

class WeatherDay {
  WeatherDay.fromJson(Json j)
    : date = DateTime.parse(j['ngay']! as String),
      min = _d(j['thap_nhat']),
      max = _d(j['cao_nhat']),
      rain = _d(j['tong_mua']),
      code = (j['ma_thoi_tiet']! as num).toInt();

  final DateTime date;
  final double min;
  final double max;
  final double rain;
  final int code;

  /// Rét theo nhiệt độ trung bình ngày (cách lớp dự báo "ret" tính): rét hại từ 13° trở xuống, rét đậm 13 đến 15°.
  String? get cold {
    final mean = (min + max) / 2;
    if (mean <= 13) return 'rét hại';
    if (mean <= 15) return 'rét đậm';
    return null;
  }
}

/// `GET /api/thoi-tiet?diem={id}`. Mọi mốc "bây giờ" lấy theo giờ máy chủ ([current]), không theo đồng hồ máy.
class WeatherReport {
  WeatherReport.fromJson(Json j)
    : points = parseList(j['diem'], WeatherPoint.fromJson),
      selectedId = j['diem_chon'] as int?,
      current = WeatherHour.fromJson(j['hien_tai']! as Json),
      hours = parseList(j['gio'], WeatherHour.fromJson),
      days = parseList(j['ngay'], WeatherDay.fromJson),
      reminder = j['nhac_mua'] is String ? j['nhac_mua']! as String : null,
      source = j['nguon'] as String? ?? 'Open-Meteo',
      updatedAt = parseTime(j['cap_nhat_luc']);

  final List<WeatherPoint> points;
  final int? selectedId;
  final WeatherHour current;
  final List<WeatherHour> hours;
  final List<WeatherDay> days;

  /// Lời nhắc mưa của máy chủ, nếu có.
  final String? reminder;
  final String source;
  final DateTime updatedAt;

  /// Vị trí giờ hiện tại trong [hours].
  int get nowIndex {
    final i = hours.indexWhere((h) => h.time == current.time);
    if (i >= 0) return i;
    final past = hours.lastIndexWhere((h) => !h.forecast);
    return past < 0 ? 0 : past;
  }

  /// [n] giờ kể từ bây giờ (gồm giờ hiện tại).
  List<WeatherHour> nextHours(int n) => hours.skip(nowIndex).take(n).toList();

  /// 24 giờ đã qua, tính cả giờ hiện tại.
  List<WeatherHour> get past24h => hours.sublist((nowIndex - 23).clamp(0, nowIndex), nowIndex + 1);

  /// Mưa 24 giờ tới, từ đầu giờ kế tiếp. Tự cộng như máy chủ: trường `mua_24h_toi` đã bị bỏ (15/12/2026).
  double get rainNext24h => hours.skip(nowIndex + 1).take(24).fold(0, (s, h) => s + h.rain);

  double get rainPast24h => past24h.fold(0, (s, h) => s + h.rain);

  /// Mưa từ 0 giờ hôm nay tới bây giờ (ô "Đã mưa").
  double get rainToday {
    final t = current.time;
    return hours
        .take(nowIndex + 1)
        .where((h) => h.time.year == t.year && h.time.month == t.month && h.time.day == t.day)
        .fold(0, (s, h) => s + h.rain);
  }

  /// Điểm cuối của "mưa 24 giờ tới": đầu giờ kế tiếp cộng 24 giờ.
  DateTime get next24hEnd => current.time.add(const Duration(hours: 25));
}

/// Một điểm của `/api/ban-do/thoi-tiet-diem` (so sánh các điểm).
class PointNow {
  PointNow.fromJson(Json j)
    : name = areaName(j['ten']! as String),
      lat = _d(j['lat']),
      lon = _d(j['lon']),
      temp = _d(j['nhiet_do']),
      condition = j['tinh_trang']! as String,
      icon = (j['icon'] as String?)?.split('/').last.replaceAll('.svg', '') ?? '',
      rain = _d(j['mua']);

  final String name;
  final double lat;
  final double lon;
  final double temp;
  final String condition;

  /// Tên icon Meteocons của máy chủ (drizzle, overcast…), dùng để chọn icon nét.
  final String icon;
  final double rain;
}
