import 'dart:io';

/// Nhật ký lỗi máy chủ và dữ liệu sai, lưu trên máy để gửi về sau.
/// shortcut: chưa có API nhận nhật ký; khi máy chủ có thì gửi tệp này rồi xoá.
class ErrorLog {
  ErrorLog(this.file);

  final File file;
  static const maxBytes = 500 * 1024;

  Future<void> add(String message) async {
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString('${DateTime.now().toIso8601String()} $message\n', mode: FileMode.append, flush: true);
      if (await file.length() > maxBytes) {
        // Xoá các dòng cũ nhất, giữ khoảng 3/4 giới hạn để không phải cắt lại ở mỗi lần ghi.
        final bytes = await file.readAsBytes();
        var cut = bytes.length - maxBytes * 3 ~/ 4;
        while (cut < bytes.length && bytes[cut - 1] != 0x0a) {
          cut++; // cắt ở đầu dòng
        }
        await file.writeAsBytes(bytes.sublist(cut), flush: true);
      }
    } catch (_) {
      // Ghi nhật ký hỏng thì bỏ qua, không làm hỏng việc tải dữ liệu.
    }
  }
}
