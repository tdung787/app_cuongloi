import '../../../core/utils/json.dart';

class Album {
  Album.fromJson(Json j)
    : slug = j['slug']! as String,
      title = j['tieu_de']! as String,
      description = j['mo_ta'] as String?,
      date = parseDate(j['ngay']),
      cover = (j['anh_bia_nho'] ?? j['anh_bia']) as String?,
      count = j['so_anh']! as int;

  final String slug;
  final String title;
  final String? description;

  /// Ngày của album (`YYYY-MM-DD`, không có giờ).
  final DateTime date;

  /// Ảnh bìa cỡ nhỏ (`anh_bia_nho`, không có thì ảnh gốc `anh_bia`).
  final String? cover;
  final int count;
}

/// Ảnh có bản gốc ([full]) và bản thu nhỏ ([thumb]). [width], [height]: cỡ ảnh gốc, để giữ chỗ khung ảnh.
class Photo {
  const Photo(this.full, this.thumb, {this.width, this.height});

  /// Ảnh của điểm trên bản đồ: `{u, t}`.
  Photo.fromJson(Json j) : this(j['u']! as String, j['t']! as String);

  /// Ảnh trong album: `{url, anh_nho, rong, cao}`.
  Photo.fromAlbumJson(Json j)
    : this(
        j['url']! as String,
        (j['anh_nho'] ?? j['url'])! as String,
        width: (j['rong'] as num?)?.toDouble(),
        height: (j['cao'] as num?)?.toDouble(),
      );

  final String full;
  final String thumb;
  final double? width;
  final double? height;

  /// Tỉ lệ rộng/cao; null khi chưa biết cỡ.
  double? get aspectRatio => width != null && height != null && width! > 0 && height! > 0 ? width! / height! : null;
}

/// `GET /api/thu-vien-anh/{slug}`.
class AlbumDetail {
  AlbumDetail.fromJson(Json j) : album = Album.fromJson(j), photos = parseList(j['anh'], Photo.fromAlbumJson);

  final Album album;
  final List<Photo> photos;
}

class Video {
  Video.fromJson(Json j)
    : title = j['tieu_de']! as String,
      description = j['mo_ta'] as String?,
      date = parseDate(j['ngay']),
      youtubeId = j['youtube_id']! as String,
      image = j['anh'] as String?;

  final String title;
  final String? description;

  /// Ngày của video (`YYYY-MM-DD`).
  final DateTime date;
  final String youtubeId;

  /// Ảnh xem trước của YouTube (`anh`).
  final String? image;

  String get thumbnail => image ?? 'https://i.ytimg.com/vi/$youtubeId/hqdefault.jpg';
}

/// Một trang danh sách có phân trang (`items`, `trang`, `so_trang`).
class Paged<T> {
  Paged.fromJson(Json j, T Function(Json json) item)
    : items = parseItems(j, item),
      page = (j['trang'] as int?) ?? 1,
      pageCount = (j['so_trang'] as int?) ?? 1;

  final List<T> items;
  final int page;
  final int pageCount;

  bool get hasMore => page < pageCount;
}
