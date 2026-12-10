import '../../../core/utils/json.dart';

/// Thẻ tin trong danh sách.
class NewsItem {
  NewsItem.fromJson(Json j)
    : slug = j['slug']! as String,
      title = j['tieu_de']! as String,
      category = CodeName.fromJson(j['chuyen_muc']! as Json),
      cover = j['anh_bia'] as String?,
      publishedAt = parseTime(j['dang_luc']),
      views = j['luot_xem']! as int,
      isNew = j['moi'] as bool? ?? false;

  final String slug;
  final String title;
  final CodeName category;

  /// Ảnh bìa cỡ thu nhỏ; null thì hiện ô ảnh trống.
  final String? cover;
  final DateTime publishedAt;
  final int views;

  /// Nhãn "Mới", do máy chủ tính (đồng hồ máy rẻ hay sai).
  final bool isNew;
}

/// `GET /api/tin-tuc?chuyen-muc=&q=&trang=`, mỗi trang 12 tin.
class NewsPage {
  NewsPage.fromJson(Json j)
    : items = parseData(j, NewsItem.fromJson),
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
      type = j['loai']! as String,
      sizeBytes = j['kich_thuoc'] as int?;

  final String name;
  final Uri url;

  /// Đuôi tệp: pdf, docx…
  final String type;
  final int? sizeBytes;
}

/// `GET /api/tin-tuc/{slug}`.
class NewsArticle {
  NewsArticle.fromJson(Json j)
    : info = NewsItem.fromJson(j),
      html = j['noi_dung_html']! as String,
      attachments = parseList(j['tep'] ?? const [], Attachment.fromJson);

  final NewsItem info;

  /// HTML máy chủ đã lọc.
  final String html;
  final List<Attachment> attachments;
}
