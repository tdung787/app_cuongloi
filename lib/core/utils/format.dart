/// Định dạng số và giờ theo kiểu Việt Nam: dấu phẩy thập phân, giờ 24.
library;

/// 0.4 → "0,4"; 2.0 → "2"; 0 → "0".
String fmtNum(num v, {int digits = 1}) {
  var s = v.toStringAsFixed(digits);
  if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  if (s == '-0') s = '0';
  return s.replaceAll('.', ',');
}

/// Nhiệt độ làm tròn: "9°".
String fmtTemp(num v) => '${v.round()}°';

String fmtMm(num v) => '${fmtNum(v)} mm';

String _two(int n) => n.toString().padLeft(2, '0');

/// "14:45".
String hhmm(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

/// "08/12".
String ddmm(DateTime t) => '${_two(t.day)}/${_two(t.month)}';

/// "13:07, 08/12".
String hhmmDdmm(DateTime t) => '${hhmm(t)}, ${ddmm(t)}';

/// "T4", "CN".
String weekdayShort(DateTime t) => t.weekday == DateTime.sunday ? 'CN' : 'T${t.weekday + 1}';

/// "08/12/2026".
String ddmmyyyy(DateTime t) => '${ddmm(t)}/${t.year}';

/// Số đếm có dấu chấm ngăn hàng nghìn: 1204 → "1.204".
String fmtCount(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

/// Dung lượng tệp: "245 KB", "1,2 MB".
String fmtBytes(int bytes) =>
    bytes < 1024 * 1024 ? '${(bytes / 1024).round()} KB' : '${fmtNum(bytes / 1024 / 1024)} MB';

/// Khoảng cách làm tròn 10 m, từ 1 km thì ghi km: "350 m", "1,2 km".
String fmtDistance(double meters) => meters < 1000 ? '${(meters / 10).round() * 10} m' : '${fmtNum(meters / 1000)} km';
