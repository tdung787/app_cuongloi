import 'dart:convert';
import 'dart:io';

class CacheEntry {
  const CacheEntry(this.body, this.savedAt, this.version);

  final Object? body;
  final DateTime savedAt;
  final String? version;
}

/// Bộ nhớ đệm JSON có thời hạn: mỗi khoá một tệp trong thư mục riêng (`cache/`).
/// Dữ liệu của người dùng nằm ở [UserStore], thư mục khác, nên [clear] không xoá nhầm.
///
/// Dùng tệp thay cho drift/hive: mỗi lần đọc ghi trọn một phản hồi API, không cần truy vấn,
/// nên khỏi sinh mã và khỏi thêm một cơ sở dữ liệu trên máy RAM 2 GB.
/// shortcut: chưa tự dọn mục cũ (tin chi tiết, mã đã tra); khi thư mục phình to thì gọi [clear] hoặc dọn theo tuổi.
class JsonCache {
  JsonCache(this.dir);

  final Directory dir;

  static var _tmpSeq = 0;

  File _file(String key) => File('${dir.path}/${base64Url.encode(utf8.encode(key))}.json');

  /// Xoá toàn bộ bộ nhớ đệm. App vẫn chạy, chỉ phải tải lại.
  Future<void> clear() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// Các khoá đang lưu (ví dụ tìm bài cẩm nang đã mở để đọc khi mất mạng).
  Future<List<String>> keys() async {
    if (!await dir.exists()) return const [];
    return [
      await for (final f in dir.list())
        if (f.path.endsWith('.json'))
          utf8.decode(base64Url.decode(f.uri.pathSegments.last.replaceFirst(RegExp(r'\.json$'), ''))),
    ];
  }

  Future<CacheEntry?> read(String key) async {
    final file = _file(key);
    try {
      if (!await file.exists()) return null;
      final map = jsonDecode(await file.readAsString()) as Map<String, Object?>;
      return CacheEntry(map['body'], DateTime.parse(map['saved_at']! as String), map['version'] as String?);
    } catch (_) {
      await file.delete().catchError((_) => file); // tệp hỏng: coi như chưa lưu
      return null;
    }
  }

  Future<void> write(String key, Object? body, {String? version, DateTime? savedAt}) async {
    await dir.create(recursive: true);
    final file = _file(key);
    // Mỗi lần ghi một tệp tạm riêng: hai lượt tải cùng địa chỉ chạy song song (lần mở đầu, bộ nhớ đệm trống)
    // không đổi tên cùng một tệp tạm. Lượt ghi sau cùng thắng.
    final tmp = File('${file.path}.${_tmpSeq++}.tmp');
    final text = jsonEncode({
      'saved_at': (savedAt ?? DateTime.now()).toIso8601String(),
      'version': version,
      'body': body,
    });
    // Ghi tệp tạm rồi đổi tên: tắt app giữa chừng không làm hỏng bản cũ.
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(file.path);
  }
}
