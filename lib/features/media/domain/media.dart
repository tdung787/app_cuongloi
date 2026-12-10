import '../../../core/utils/json.dart';

class Album {
  Album.fromJson(Json j)
    : slug = j['slug']! as String,
      title = j['tieu_de']! as String,
      description = j['mo_ta'] as String?,
      date = parseTime(j['ngay']),
      cover = j['anh_bia'] as String?,
      count = j['so_anh']! as int;

  final String slug;
  final String title;
  final String? description;
  final DateTime date;
  final String? cover;
  final int count;
}

/// Ảnh có bản gốc ([full]) và bản thu nhỏ ([thumb]), cùng cách đặt tên `u`/`t` với ảnh điểm bản đồ.
class Photo {
  Photo.fromJson(Json j) : full = j['u']! as String, thumb = j['t']! as String;

  final String full;
  final String thumb;
}

/// `GET /api/thu-vien-anh/{slug}`.
class AlbumDetail {
  AlbumDetail.fromJson(Json j) : album = Album.fromJson(j), photos = parseList(j['anh'], Photo.fromJson);

  final Album album;
  final List<Photo> photos;
}

class Video {
  Video.fromJson(Json j)
    : title = j['tieu_de']! as String,
      description = j['mo_ta'] as String?,
      date = parseTime(j['ngay']),
      youtubeId = j['youtube_id']! as String;

  final String title;
  final String? description;
  final DateTime date;
  final String youtubeId;

  /// Ảnh bìa lấy từ YouTube.
  String get thumbnail => 'https://i.ytimg.com/vi/$youtubeId/hqdefault.jpg';
}
