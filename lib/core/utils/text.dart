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
