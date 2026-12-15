import '../../../core/utils/json.dart';

/// Cốt lõi: `slug`, `tieu_de`.
class Album {
  Album.fromJson(Json j)
    : slug = core(textOf(j['slug']), 'slug'),
      title = core(textOf(j['tieu_de']), 'tieu_de'),
      description = textOf(j['mo_ta']),
      date = dateOf(j['ngay']),
      cover = textOf(j['anh_bia_nho']) ?? textOf(j['anh_bia']),
      count = intOf(j['so_anh']);

  final String slug;
  final String title;
  final String? description;

  /// Ngày của album (`YYYY-MM-DD`, không có giờ).
  final DateTime? date;

  /// Ảnh bìa cỡ nhỏ (`anh_bia_nho`, không có thì ảnh gốc `anh_bia`).
  final String? cover;
  final int? count;
}

/// Ảnh có bản gốc ([full]) và bản thu nhỏ ([thumb]). [width], [height]: cỡ ảnh gốc, để giữ chỗ khung ảnh.
class Photo {
  const Photo(this.full, this.thumb, {this.width, this.height});

  /// Ảnh của điểm trên bản đồ: `{u, t}`.
  Photo.fromJson(Json j) : this(core(textOf(j['u']), 'u'), textOf(j['t']) ?? j['u']! as String);

  /// Ảnh trong album: `{url, anh_nho, rong, cao}`. Cốt lõi: `url`.
  Photo.fromAlbumJson(Json j)
    : this(
        core(textOf(j['url']), 'url'),
        textOf(j['anh_nho']) ?? j['url']! as String,
        width: numOf(j['rong']),
        height: numOf(j['cao']),
      );

  final String full;
  final String thumb;
  final double? width;
  final double? height;

  /// Tỉ lệ rộng/cao; null khi chưa biết cỡ.
  double? get aspectRatio => width != null && height != null && width! > 0 && height! > 0 ? width! / height! : null;
}

/// `GET /api/thu-vien-anh/{slug}`. Cốt lõi: như [Album], thêm `anh`.
class AlbumDetail {
  AlbumDetail.fromJson(Json j) : album = Album.fromJson(j), photos = parseList(j['anh'], Photo.fromAlbumJson, 'anh');

  final Album album;
  final List<Photo> photos;
}

/// Cốt lõi: `tieu_de`, `youtube_id`.
class Video {
  Video.fromJson(Json j)
    : title = core(textOf(j['tieu_de']), 'tieu_de'),
      description = textOf(j['mo_ta']),
      date = dateOf(j['ngay']),
      youtubeId = core(textOf(j['youtube_id']), 'youtube_id'),
      image = textOf(j['anh']);

  final String title;
  final String? description;

  /// Ngày của video (`YYYY-MM-DD`).
  final DateTime? date;
  final String youtubeId;

  /// Ảnh xem trước của YouTube (`anh`).
  final String? image;

  String get thumbnail => image ?? 'https://i.ytimg.com/vi/$youtubeId/hqdefault.jpg';
}

/// Một trang danh sách có phân trang (`items`, `trang`, `so_trang`).
class Paged<T> {
  Paged.fromJson(Json j, T Function(Json json) item)
    : items = parseList(j['items'], item),
      page = intOf(j['trang']),
      pageCount = intOf(j['so_trang']);

  final List<T> items;

  /// Thiếu số trang thì không tải thêm.
  final int? page;
  final int? pageCount;

  bool get hasMore => page != null && pageCount != null && page! < pageCount!;
}
