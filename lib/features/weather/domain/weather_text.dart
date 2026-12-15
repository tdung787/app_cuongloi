import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/format.dart';
import 'weather.dart';

/// Tên tình trạng theo mã WMO, cùng cách gọi với web.
String wmoText(int code) => switch (code) {
  0 => 'Trời quang',
  1 => 'Ít mây',
  2 => 'Có mây',
  3 => 'Nhiều mây',
  45 || 48 => 'Sương mù',
  51 || 53 || 55 => 'Mưa phùn',
  56 || 57 => 'Mưa phùn lạnh',
  61 => 'Mưa nhỏ',
  63 => 'Mưa vừa',
  65 => 'Mưa to',
  66 || 67 => 'Mưa lạnh',
  71 || 73 || 75 || 77 => 'Tuyết',
  80 => 'Mưa rào nhẹ',
  81 => 'Mưa rào',
  82 => 'Mưa rào rất to',
  85 || 86 => 'Mưa tuyết',
  95 => 'Dông',
  96 || 99 => 'Dông kèm mưa đá',
  _ => 'Không rõ',
};

bool _isDay(DateTime t) => t.hour >= 6 && t.hour < 18;

/// Icon nét theo mã WMO; trời quang và ít mây có bản ngày, đêm.
IconData wmoIcon(int code, DateTime time) => switch (code) {
  0 => _isDay(time) ? LucideIcons.sun : LucideIcons.moon,
  1 || 2 => _isDay(time) ? LucideIcons.cloudSun : LucideIcons.cloudMoon,
  3 => LucideIcons.cloud,
  45 || 48 => LucideIcons.cloudFog,
  51 || 53 || 55 || 56 || 57 => LucideIcons.cloudDrizzle,
  61 || 63 || 66 || 80 || 81 => LucideIcons.cloudRain,
  65 || 67 || 82 => LucideIcons.cloudRainWind,
  71 || 73 || 75 || 77 || 85 || 86 => LucideIcons.cloudSnow,
  95 || 96 || 99 => LucideIcons.cloudLightning,
  _ => LucideIcons.cloud,
};

/// Icon theo tên icon Meteocons của máy chủ (`/api/ban-do/thoi-tiet-diem`).
IconData meteoconIcon(String name) {
  if (name.contains('thunder')) return LucideIcons.cloudLightning;
  if (name.contains('snow') || name.contains('sleet')) return LucideIcons.cloudSnow;
  if (name.contains('drizzle')) return LucideIcons.cloudDrizzle;
  if (name.contains('rain')) return LucideIcons.cloudRain;
  if (name.contains('fog') || name.contains('mist') || name.contains('haze')) return LucideIcons.cloudFog;
  if (name.contains('partly-cloudy-night')) return LucideIcons.cloudMoon;
  if (name.contains('partly-cloudy')) return LucideIcons.cloudSun;
  if (name.contains('clear-night')) return LucideIcons.moon;
  if (name.contains('clear')) return LucideIcons.sun;
  return LucideIcons.cloud;
}

/// Mưa to: từ 5 mm/giờ (lời nhắc, cột chart-rain-peak).
const heavyRainMm = 5.0;

/// Dưới 13° là rét đậm, rét hại: số tô màu chart-cold.
/// So trên số đã làm tròn như đang hiện, để 12,6° (hiện "13°") không bị tô tím.
bool isCold(num temp) => temp.round() < 13;

/// Mô tả thẻ "Bây giờ": "Nhiều mây, rét".
String nowText(WeatherReport w) {
  final cold = w.currentTemp <= 15;
  final code = w.current.code;
  if (code == null) return cold ? 'Rét' : '';
  return '${wmoText(code)}${cold ? ', rét' : ''}';
}

/// "Ngày mai: 5° đến 10°, rét hại".
String? tomorrowText(WeatherReport w) {
  final t = w.current.time;
  final tomorrow = DateTime(t.year, t.month, t.day + 1);
  final d = w.days.where((d) => d.date == tomorrow).firstOrNull;
  if (d == null || d.min == null || d.max == null) return null;
  final cold = d.cold;
  // Dấu cách không ngắt dòng: chữ to vẫn giữ "đến 18°" đi liền.
  return 'Ngày mai: ${fmtTemp(d.min!)} đến\u00A0${fmtTemp(d.max!)}${cold == null ? '' : ', $cold'}';
}

/// Lời nhắc dưới dải giờ: khi mưa to từ 5 mm/giờ hoặc khi rét (24 giờ tới).
List<String> reminders(WeatherReport w) {
  final next = w.nextHours(24);
  final out = <String>[?w.reminder];
  if (w.reminder == null && next.any((h) => (h.rain ?? 0) >= heavyRainMm)) {
    out.add('Sắp có mưa to trên 5 mm/giờ. Không đi qua ngầm, tràn và tránh xa taluy.');
  }
  final temps = next.map((h) => h.temp).nonNulls;
  if (temps.isNotEmpty) {
    final low = temps.reduce((a, b) => a < b ? a : b);
    if (isCold(low)) {
      out.add('Trời rét, đêm nay xuống ${fmtTemp(low)}. Giữ ấm khi ra ngoài, không đốt than sưởi trong phòng kín.');
    }
  }
  return out;
}

const _compass = ['Bắc', 'Đông Bắc', 'Đông', 'Đông Nam', 'Nam', 'Tây Nam', 'Tây', 'Tây Bắc'];

String compass(double deg) => _compass[((deg % 360) / 45).round() % 8];

/// "Đông Bắc, thổi về Tây Nam".
String windText(double from) => '${compass(from)}, thổi về ${compass(from + 180)}';

/// "Hôm nay", "T4 09/12".
String dayLabel(WeatherDay d, DateTime today) =>
    d.date.year == today.year && d.date.month == today.month && d.date.day == today.day
    ? 'Hôm nay'
    : '${weekdayShort(d.date)} ${ddmm(d.date)}';

/// Ảnh nền thẻ thời tiết theo tình trạng.
String backdropAsset(int? code) {
  final name = code == null
      ? 'may'
      : code <= 1
      ? 'nang'
      : code <= 48
      ? 'may'
      : 'mua';
  return 'assets/images/weather/$name.webp';
}
