import '../../../core/utils/json.dart';

/// Tin đăng trong chừng này (so với giờ máy chủ) thì có nhãn "Mới" (mục 3.4 của docs/doi-chieu-api.md).
const newWindow = Duration(hours: 48);

/// Thẻ tin trong danh sách. Cốt lõi: `slug`, `tieu_de`. [serverNow]: giờ máy chủ của phản hồi (header `Date`), để tính nhãn "Mới".
class NewsItem {
  NewsItem.fromJson(Json j, {DateTime? serverNow})
    : slug = core(textOf(j['slug']), 'slug'),
      title = core(textOf(j['tieu_de']), 'tieu_de'),
      category = _category(j),
      image = textOf(j['anh']),
      thumb = textOf(j['anh_nho']) ?? textOf(j['anh']),
      publishedAt = timeOf(j['xuat_ban_luc']),
      webUrl = textOf(j['url']) == null ? null : Uri.tryParse(j['url']! as String),
      isNew = _isNew(timeOf(j['xuat_ban_luc']), serverNow);

  /// Tên chuyên mục là chữ của danh mục (`chuyen_muc[].nhan`), máy chủ gửi kèm sẵn ở `chuyen_muc_nhan`.
  static CodeName? _category(Json j) {
    final key = textOf(j['chuyen_muc']), name = textOf(j['chuyen_muc_nhan']);
    return key == null && name == null ? null : CodeName(key ?? '', name ?? key!);
  }

  static bool _isNew(DateTime? at, DateTime? serverNow) => at != null && serverNow != null && isNewAt(at, serverNow);

  final String slug;
  final String title;

  /// Null khi máy chủ không gửi chuyên mục: ẩn nhãn.
  final CodeName? category;

  /// Ảnh lớn (`anh`): máy chủ luôn gửi, tin không có ảnh thì là ảnh minh hoạ theo chuyên mục.
  final String? image;

  /// Ảnh nhỏ cho thẻ tin (`anh_nho`, không có thì `anh`).
  final String? thumb;
  final DateTime? publishedAt;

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
    : items = parseList(j['items'], (i) => NewsItem.fromJson(i, serverNow: serverDateOf(j))),
      page = intOf(j['trang']),
      pageCount = intOf(j['so_trang']);

  final List<NewsItem> items;

  /// Thiếu số trang thì không tải thêm.
  final int? page;
  final int? pageCount;

  bool get hasMore => page != null && pageCount != null && page! < pageCount!;
}

class Attachment {
  Attachment.fromJson(Json j)
    : name = textOf(j['ten']) ?? 'Tệp đính kèm',
      url = Uri.parse(core(textOf(j['url']), 'url')),
      type = fileTypeLabel(textOf(j['loai']), j['url']! as String),
      sizeBytes = intOf(j['kich_thuoc']);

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

/// `GET /api/tin-tuc/{slug}`. Cốt lõi: như [NewsItem], thêm `doan_van`.
class NewsArticle {
  NewsArticle.fromJson(Json j)
    : info = NewsItem.fromJson(j, serverNow: serverDateOf(j)),
      paragraphs = [
        for (final p in core(j['doan_van'] is List ? j['doan_van']! as List : null, 'doan_van'))
          if (textOf(p) case final text?) text.trim(),
      ],
      source = textOf(j['nguon']),
      attachments = parseOptionalList(j['tep_dinh_kem'], Attachment.fromJson);

  final NewsItem info;

  /// Các đoạn văn thuần (`doan_van`), không có HTML.
  final List<String> paragraphs;
  final String? source;
  final List<Attachment> attachments;
}
