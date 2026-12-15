import '../../../core/utils/text.dart';
import '../../../core/utils/json.dart';

/// Một điểm thời tiết của `/api/thoi-tiet`. Tên bỏ phần toạ độ: "Khu vực 1 (22.368, 106.185)" → "Khu vực 1".
class WeatherPoint {
  WeatherPoint.fromJson(Json j) : id = core(intOf(j['id']), 'id'), name = areaName(core(textOf(j['ten']), 'ten'));

  final int id;
  final String name;
}

/// Cốt lõi: `t`. Trường khác thiếu thì null, màn hình ẩn phần đó.
class WeatherHour {
  WeatherHour.fromJson(Json j)
    : time = DateTime.fromMillisecondsSinceEpoch(core(intOf(j['t']), 't') * 1000),
      temp = numOf(j['nhiet_do']),
      humidity = intOf(j['do_am']),
      rain = numOf(j['luong_mua']),
      rainChance = intOf(j['xac_suat_mua']),
      code = intOf(j['ma_thoi_tiet']),
      wind = numOf(j['toc_do_gio']),
      windFrom = numOf(j['huong_gio']),
      forecast = j['la_du_bao'] is bool ? j['la_du_bao']! as bool : null;

  final DateTime time;
  final double? temp;
  final int? humidity;

  /// mm trong giờ.
  final double? rain;
  final int? rainChance;

  /// Mã thời tiết WMO (Open-Meteo).
  final int? code;

  /// km/h.
  final double? wind;

  /// Hướng gió thổi tới từ đó, độ (0 là Bắc).
  final double? windFrom;

  /// Null khi máy chủ không gửi `la_du_bao`.
  final bool? forecast;
}

/// Cốt lõi: `ngay`.
class WeatherDay {
  WeatherDay.fromJson(Json j)
    : date = core(dateOf(j['ngay']), 'ngay'),
      min = numOf(j['thap_nhat']),
      max = numOf(j['cao_nhat']),
      rain = numOf(j['tong_mua']),
      code = intOf(j['ma_thoi_tiet']);

  final DateTime date;
  final double? min;
  final double? max;
  final double? rain;
  final int? code;

  /// Rét theo nhiệt độ trung bình ngày (cách lớp dự báo "ret" tính): rét hại từ 13° trở xuống, rét đậm 13 đến 15°.
  String? get cold {
    if (min == null || max == null) return null;
    final mean = (min! + max!) / 2;
    if (mean <= 13) return 'rét hại';
    if (mean <= 15) return 'rét đậm';
    return null;
  }
}

/// `GET /api/thoi-tiet?diem={id}`. Mọi mốc "bây giờ" lấy theo giờ máy chủ ([current]), không theo đồng hồ máy.
/// Cốt lõi: giờ và nhiệt độ hiện tại (`hien_tai.t`, `hien_tai.nhiet_do`), không có thì lấy ở `gio`.
class WeatherReport {
  factory WeatherReport.fromJson(Json j) {
    final hours = parseOptionalList(j['gio'], WeatherHour.fromJson);
    WeatherHour? usable(WeatherHour? h) => h?.temp == null ? null : h;
    final now = parseOptionalList([j['hien_tai']], WeatherHour.fromJson).firstOrNull;
    final lastMeasured = hours.where((h) => h.forecast == false).lastOrNull;
    return WeatherReport._(j, core(usable(now) ?? usable(lastMeasured), 'hien_tai'), hours);
  }

  WeatherReport._(Json j, this.current, this.hours)
    : points = parseOptionalList(j['diem'], WeatherPoint.fromJson),
      selectedId = intOf(j['diem_chon']),
      days = parseOptionalList(j['ngay'], WeatherDay.fromJson),
      reminder = textOf(j['nhac_mua']),
      source = textOf(j['nguon']) ?? 'Open-Meteo',
      updatedAt = timeOf(j['cap_nhat_luc']);

  final List<WeatherPoint> points;
  final int? selectedId;

  /// Luôn có nhiệt độ ([WeatherHour.temp] khác null).
  final WeatherHour current;
  final List<WeatherHour> hours;
  final List<WeatherDay> days;

  /// Lời nhắc mưa của máy chủ, nếu có.
  final String? reminder;
  final String source;

  /// Null thì ẩn "Cập nhật …".
  final DateTime? updatedAt;

  double get currentTemp => current.temp!;

  /// Vị trí giờ hiện tại trong [hours].
  int get nowIndex {
    final i = hours.indexWhere((h) => h.time == current.time);
    if (i >= 0) return i;
    final past = hours.lastIndexWhere((h) => h.forecast == false);
    return past < 0 ? 0 : past;
  }

  /// [n] giờ kể từ bây giờ (gồm giờ hiện tại).
  List<WeatherHour> nextHours(int n) => hours.skip(nowIndex).take(n).toList();

  /// 24 giờ đã qua, tính cả giờ hiện tại.
  List<WeatherHour> get past24h =>
      hours.isEmpty ? const [] : hours.sublist((nowIndex - 23).clamp(0, nowIndex), nowIndex + 1);

  /// Tổng mưa; null khi không có giờ nào hoặc có giờ thiếu lượng mưa (tổng thiếu sẽ thấp hơn thật).
  static double? _rainSum(Iterable<WeatherHour> hours) =>
      hours.isEmpty || hours.any((h) => h.rain == null) ? null : hours.fold<double>(0, (s, h) => s + h.rain!);

  /// Mưa 24 giờ tới, từ đầu giờ kế tiếp. Tự cộng như máy chủ: trường `mua_24h_toi` đã bị bỏ (15/12/2026).
  double? get rainNext24h => _rainSum(hours.skip(nowIndex + 1).take(24));

  double? get rainPast24h => _rainSum(past24h);

  /// Mưa từ 0 giờ hôm nay tới bây giờ (ô "Đã mưa").
  double? get rainToday {
    final t = current.time;
    return _rainSum(
      hours.take(nowIndex + 1).where((h) => h.time.year == t.year && h.time.month == t.month && h.time.day == t.day),
    );
  }

  /// Điểm cuối của "mưa 24 giờ tới": đầu giờ kế tiếp cộng 24 giờ.
  DateTime get next24hEnd => current.time.add(const Duration(hours: 25));
}

/// Một điểm của `/api/ban-do/thoi-tiet-diem` (so sánh các điểm). Cốt lõi: `ten`.
class PointNow {
  PointNow.fromJson(Json j)
    : name = areaName(core(textOf(j['ten']), 'ten')),
      lat = numOf(j['lat']),
      lon = numOf(j['lon']),
      temp = numOf(j['nhiet_do']),
      condition = textOf(j['tinh_trang']),
      icon = textOf(j['icon'])?.split('/').last.replaceAll('.svg', ''),
      rain = numOf(j['mua']);

  final String name;
  final double? lat;
  final double? lon;
  final double? temp;
  final String? condition;

  /// Tên icon Meteocons của máy chủ (drizzle, overcast…), dùng để chọn icon nét.
  final String? icon;
  final double? rain;
}
