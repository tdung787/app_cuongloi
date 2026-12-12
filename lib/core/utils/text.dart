const _vi = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

final _fold = {
  for (final e in _vi.entries)
    for (final c in e.value.split('')) c: e.key,
};

/// Chữ thường, bỏ dấu tiếng Việt, để tìm không phân biệt dấu: "Sạt lở" → "sat lo".
String foldVi(String s) {
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    if (r >= 0x300 && r <= 0x36f) continue; // dấu rời (chữ dựng sẵn kiểu NFD)
    final c = String.fromCharCode(r);
    b.write(_fold[c] ?? c);
  }
  return b.toString();
}

/// Tên khu vực bỏ phần toạ độ máy chủ gắn ở cuối: "Khu vực 4 (22.296, 106.146)" → "Khu vực 4".
String areaName(String name) => name.replaceFirst(RegExp(r'\s*\([^()]*\)\s*$'), '');

/// Khoá so tên thôn ở mọi chỗ (danh mục, xom.geojson, điểm thời tiết, khu_vuc của bản tin): bỏ "(…)" ở cuối,
/// bỏ tiền tố "Thôn " hoặc "Xóm " (giữ "Bản"), gộp khoảng trắng, chữ thường. "Thôn  Bản Cằm (22.28, 106.15)" → "bản cằm".
String hamletKey(String name) =>
    areaName(name)
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceFirst(RegExp(r'^(thôn|xóm) ', caseSensitive: false), '')
        .toLowerCase();

/// Hai tên chỉ cùng một thôn (theo [hamletKey]).
bool sameHamlet(String a, String b) => hamletKey(a) == hamletKey(b);
