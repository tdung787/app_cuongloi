import '../../../core/utils/json.dart';

/// Tin đăng trong chừng này (so với giờ máy chủ) thì có nhãn "Mới" (mục 3.4 của docs/doi-chieu-api.md).
const newWindow = Duration(hours: 48);

/// Thẻ tin trong danh sách. [serverNow]: giờ máy chủ của phản hồi (header `Date`), để tính nhãn "Mới".
class NewsItem {
  NewsItem.fromJson(Json j, {DateTime? serverNow})
    : slug = j['slug']! as String,
      title = j['tieu_de']! as String,
      // Tên chuyên mục là chữ của danh mục (`chuyen_muc[].nhan`), máy chủ gửi kèm sẵn ở `chuyen_muc_nhan`.
      category = CodeName(j['chuyen_muc']! as String, (j['chuyen_muc_nhan'] ?? j['chuyen_muc'])! as String),
      image = j['anh'] as String?,
      thumb = (j['anh_nho'] ?? j['anh']) as String?,
      publishedAt = parseTime(j['xuat_ban_luc']),
      webUrl = j['url'] is String ? Uri.tryParse(j['url']! as String) : null,
      isNew = serverNow != null && isNewAt(parseTime(j['xuat_ban_luc']), serverNow);

  final String slug;
  final String title;
  final CodeName category;

  /// Ảnh lớn (`anh`): máy chủ luôn gửi, tin không có ảnh thì là ảnh minh hoạ theo chuyên mục.
  final String? image;

  /// Ảnh nhỏ cho thẻ tin (`anh_nho`, không có thì `anh`).
  final String? thumb;
  final DateTime publishedAt;

  /// Trang web của tin, để chia sẻ.
  final Uri? webUrl;

  /// Nhãn "Mới": app tự tính theo giờ máy chủ, không theo đồng hồ máy (đồng hồ máy rẻ hay sai).
  final bool isNew;
}

/// Đăng trong [newWindow] tính tới [serverNow].
bool isNewAt(DateTime publishedAt, DateTime serverNow) {
  final age = serverNow.difference(publishedAt);
  return !age.isNegative && age < newWindow;
}

/// `GET /api/tin-tuc?chuyen-muc=&q=&trang=`, mỗi trang 12 tin.
class NewsPage {
  NewsPage.fromJson(Json j)
    : items = parseItems(j, (i) => NewsItem.fromJson(i, serverNow: serverDateOf(j))),
      page = j['trang']! as int,
      pageCount = j['so_trang']! as int,
      total = j['tong']! as int;

  final List<NewsItem> items;
  final int page;
  final int pageCount;
  final int total;

  bool get hasMore => page < pageCount;
}

class Attachment {
  Attachment.fromJson(Json j)
    : name = j['ten']! as String,
      url = Uri.parse(j['url']! as String),
      type = fileTypeLabel(j['loai'] as String?, j['url']! as String),
      sizeBytes = (j['kich_thuoc'] as num?)?.toInt();

  final String name;
  final Uri url;

  /// Nhãn kiểu tệp: PDF, DOCX…
  final String type;
  final int? sizeBytes;
}

const _mimeLabels = {
  'application/pdf': 'PDF',
  'application/msword': 'DOC',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document': 'DOCX',
  'application/vnd.ms-excel': 'XLS',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'XLSX',
  'application/vnd.ms-powerpoint': 'PPT',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation': 'PPTX',
  'application/zip': 'ZIP',
  'text/plain': 'TXT',
  'image/jpeg': 'JPG',
  'image/png': 'PNG',
};

/// Kiểu MIME (`loai`) ra nhãn ngắn; kiểu lạ thì lấy đuôi tệp trong [url], không có nữa thì "Tệp".
String fileTypeLabel(String? mime, String url) {
  if (_mimeLabels[mime?.toLowerCase()] case final label?) return label;
  final path = Uri.tryParse(url)?.path ?? url;
  final dot = path.lastIndexOf('.');
  return dot >= 0 && dot < path.length - 1 ? path.substring(dot + 1).toUpperCase() : 'Tệp';
}

/// `GET /api/tin-tuc/{slug}`.
class NewsArticle {
  NewsArticle.fromJson(Json j)
    : info = NewsItem.fromJson(j, serverNow: serverDateOf(j)),
      paragraphs = [
        for (final p in j['doan_van']! as List)
          if ((p as String).trim().isNotEmpty) p.trim(),
      ],
      source = j['nguon'] as String?,
      attachments = parseList(j['tep_dinh_kem'] ?? const [], Attachment.fromJson);

  final NewsItem info;

  /// Các đoạn văn thuần (`doan_van`), không có HTML.
  final List<String> paragraphs;
  final String? source;
  final List<Attachment> attachments;
}
