import '../utils/json.dart';

/// Tên của dữ liệu mẫu máy chủ dùng để thử: bắt đầu bằng "[MẪU]" hoặc chứa "THỬ NGHIỆM", không phân biệt hoa thường.
bool isSampleName(Object? name) {
  if (name is! String) return false;
  final s = name.trim().toLowerCase();
  return s.startsWith('[mẫu]') || s.contains('thử nghiệm');
}

/// Bỏ thôn, bản tin, tin, album, video mẫu khỏi phản hồi của [path]. Trả về null khi cả phản hồi là một mục mẫu
/// (chi tiết tin, chi tiết album): coi như không có.
///
/// Không đụng tới `khu_vuc` của bản tin: bỏ hết tên trong đó sẽ biến bản tin của một thôn thành bản tin toàn xã.
Object? dropSamples(String path, Object? body) {
  if (body is List) return _keep(body); // /ban-do/thoi-tiet-diem
  if (body is! Json) return body;
  if (_isSample(body)) return null;
  final lists = {
    'items', // /canh-bao, /tin-tuc, /thu-vien-anh, /video
    'canh_bao', // /trang-chu
    'thon', // /danh-muc
    'diem', // /thoi-tiet
    if (path.endsWith('/xom.geojson')) 'features',
  };
  return {
    for (final MapEntry(:key, :value) in body.entries) key: value is List && lists.contains(key) ? _keep(value) : value,
  };
}

List<Object?> _keep(List<Object?> list) => [
  for (final e in list)
    if (!_isSample(e)) e,
];

bool _isSample(Object? e) => switch (e) {
  {'properties': final Json p} => isSampleName(p['ten']),
  final Json j => isSampleName(j['tieu_de']) || isSampleName(j['ten']),
  _ => isSampleName(e),
};
