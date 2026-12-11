/// Thời gian giữ dữ liệu trên máy (mục "Bộ nhớ đệm trên máy" trong đặc tả). Gom một chỗ để dễ đổi.
/// Dữ liệu theo `version`/`phien_ban` (lớp bản đồ, dự báo lưới) không dùng thời gian, xem [CachedLoader].
abstract final class CachePolicy {
  static const weather = Duration(minutes: 10);
  static const news = Duration(minutes: 2); // tin, cảnh báo, trang chủ

  // Đặc tả chưa ghi, tạm đặt:
  static const mapIndex = Duration(minutes: 5); // danh sách lớp, nơi đọc version của từng lớp
  static const forecast = Duration(minutes: 10); // mục lục dự báo lưới (máy chủ tính lại mỗi giờ)
  static const catalog = Duration(days: 1); // thôn, loại phản ánh, chuyên mục, số điện thoại
  static const media = Duration(minutes: 30); // album ảnh, video
  static const report = Duration(minutes: 2); // trạng thái một phản ánh
}
