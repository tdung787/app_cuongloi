import 'dart:convert';
import 'dart:io';

/// Dữ liệu của người dùng, không có thời hạn: chỉ app hoặc người dùng xoá.
enum UserKey {
  /// Mã các phản ánh đã gửi từ máy này.
  myReports,

  /// Phản ánh chờ gửi khi mất mạng (kèm Idempotency-Key).
  outbox,

  /// Bản nháp form phản ánh (kèm Idempotency-Key).
  draft,

  /// Thôn đã chọn.
  hamlet,

  /// Cài đặt: điểm thời tiết đã chọn, cài đặt thông báo…
  settings,

  /// Lần bật màn khẩn gần nhất của từng điểm (giới hạn 6 giờ).
  dangerAlerts,

  /// Id các bản tin đã bật hộp báo vùng nguy hiểm trên máy này (mỗi bản tin một lần).
  warnedWarnings,
}

/// Kho dữ liệu người dùng, thư mục `user/`, tách khỏi bộ nhớ đệm có thời hạn (`cache/`).
/// Ảnh của phản ánh lưu ở [filesDir].
class UserStore {
  UserStore(this.dir);

  final Directory dir;

  Directory get filesDir => Directory('${dir.path}/files');

  File _file(UserKey key) => File('${dir.path}/${key.name}.json');

  Future<Object?> read(UserKey key) async {
    final file = _file(key);
    if (!await file.exists()) return null;
    try {
      return jsonDecode(await file.readAsString());
    } on FormatException {
      // Không xoá tệp hỏng: giữ lại để còn cứu dữ liệu người dùng.
      return null;
    }
  }

  Future<void> write(UserKey key, Object? value) async {
    await dir.create(recursive: true);
    final file = _file(key);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(value), flush: true);
    await tmp.rename(file.path); // tắt app giữa chừng không làm hỏng bản cũ
  }

  Future<void> delete(UserKey key) async {
    final file = _file(key);
    if (await file.exists()) await file.delete();
  }
}
