import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/data/providers.dart';
import '../../../core/utils/uuid.dart';

/// Ảnh của phản ánh: chụp hoặc chọn, nén, lưu trong thư mục dữ liệu người dùng (`user/files/{khoá}/`).
/// Bản nháp và hàng chờ giữ bản cỡ gửi được; gửi xong chỉ giữ bản thu nhỏ, không bao giờ giữ bản gốc.
/// Tách lớp để test thay bằng bản giả (widget test không đọc ghi tệp thật được).
class ReportPhotos {
  ReportPhotos(this.dir);

  final Directory dir;
  final _picker = ImagePicker();

  /// Cạnh ngắn sau khi nén: ảnh 4:3 thành 1600 × 1200 (khoảng 300-500 KB, gửi được qua 3G)
  /// và 400 × 300 cho bản thu nhỏ. Thư viện nén không phóng to ảnh nhỏ hơn.
  static const sendEdge = 1200;
  static const thumbEdge = 300;

  File file(String name) => File('${dir.path}/$name');

  /// Mở máy ảnh hoặc thư viện, trả về đường dẫn tạm của ảnh gốc. Người dùng huỷ thì trả danh sách rỗng.
  /// Không xin bản đầy đủ của ảnh (requestFullMetadata): iOS mở thư viện mà không hỏi quyền,
  /// và app cũng bỏ EXIF khi nén. Màn giải thích quyền máy ảnh nằm ở form.
  Future<List<String>> pick({required bool camera, required int limit}) async {
    if (camera) {
      final x = await _picker.pickImage(source: ImageSource.camera, requestFullMetadata: false);
      return [?x?.path];
    }
    // Máy cũ có thể bỏ qua giới hạn số ảnh: form tự cắt và báo lỗi.
    final xs = limit < 2
        ? [?await _picker.pickImage(source: ImageSource.gallery, requestFullMetadata: false)]
        : await _picker.pickMultiImage(limit: limit, requestFullMetadata: false);
    return [for (final x in xs) x.path];
  }

  /// Android có thể tắt app khi đang mở máy ảnh (máy ít RAM). Mở lại form thì lấy lại ảnh vừa chụp.
  Future<List<String>> lost() async {
    if (!Platform.isAndroid) return const [];
    final r = await _picker.retrieveLostData();
    return [for (final x in r.files ?? const <XFile>[]) x.path];
  }

  /// Thư mục tạm của ảnh vừa nén, chưa nằm trong bản nháp nào.
  static const tempDir = 'tam';

  /// Nén ảnh gốc về cỡ gửi được (JPEG, xoay đúng chiều, bỏ EXIF nên bỏ cả toạ độ trong ảnh), xoá ảnh gốc tạm.
  /// Ảnh nén nằm trong [tempDir]; lưu bản nháp xong mới gọi [commit] để chuyển sang thư mục của phản ánh.
  /// Tắt app ở giữa thì ảnh chỉ sót lại trong [tempDir], [sweepTemp] dọn sau.
  Future<String> store(String reportKey, String rawPath) async {
    final name = '$tempDir/${uuidV4()}.jpg';
    await file(name).parent.create(recursive: true);
    final out = await FlutterImageCompress.compressAndGetFile(
      rawPath,
      file(name).path,
      minWidth: sendEdge,
      minHeight: sendEdge,
      quality: 80,
    );
    await _deleteQuietly(File(rawPath));
    if (out == null) throw const FileSystemException('Không nén được ảnh');
    return name;
  }

  /// Tên ảnh trong thư mục của phản ánh [reportKey], ứng với ảnh tạm [tempName].
  String finalName(String reportKey, String tempName) => '$reportKey/${tempName.split('/').last}';

  /// Chuyển ảnh tạm sang thư mục của phản ánh (sau khi bản nháp đã ghi tên mới).
  Future<void> commit(String tempName, String name) async {
    await file(name).parent.create(recursive: true);
    await file(tempName).rename(file(name).path);
  }

  Future<bool> exists(String name) => file(name).exists();

  /// Xoá ảnh tạm cũ hơn [olderThan]: ảnh nén xong mà app bị tắt trước khi kịp ghi vào bản nháp.
  Future<void> sweepTemp({Duration olderThan = const Duration(days: 1), DateTime? now}) async {
    final dir = Directory('${this.dir.path}/$tempDir');
    if (!await dir.exists()) return;
    final cutoff = (now ?? DateTime.now()).subtract(olderThan);
    await for (final e in dir.list()) {
      if (e is File && (await e.lastModified()).isBefore(cutoff)) await _deleteQuietly(e);
    }
  }

  /// Tạo bản thu nhỏ bên cạnh bản gửi, giữ bản gửi (xoá sau khi đã lưu xong, xem ReportsNotifier).
  Future<String> thumbnail(String name) async {
    final thumb = name.replaceFirst(RegExp(r'\.jpg$'), '_t.jpg');
    final out = await FlutterImageCompress.compressAndGetFile(
      file(name).path,
      file(thumb).path,
      minWidth: thumbEdge,
      minHeight: thumbEdge,
      quality: 70,
    );
    if (out == null) throw const FileSystemException('Không tạo được ảnh thu nhỏ');
    return thumb;
  }

  Future<void> delete(Iterable<String> names) async {
    for (final n in names) {
      await _deleteQuietly(file(n));
    }
  }

  /// Thân `multipart/form-data` của `POST /api/phan-anh`. Tạo mới ở mỗi lần gửi: dio không gửi lại được FormData cũ.
  Future<Object> payload(Map<String, String> fields, List<String> photos) async => FormData.fromMap({
    ...fields,
    'anh[]': [for (final p in photos) await MultipartFile.fromFile(file(p).path, filename: p.split('/').last)],
  });

  static Future<void> _deleteQuietly(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } on FileSystemException {
      // Tệp đang bị khoá hay đã mất: bỏ qua, không làm hỏng việc gửi.
    }
  }
}

final reportPhotosProvider = Provider((ref) => ReportPhotos(ref.watch(userStoreProvider).filesDir));
