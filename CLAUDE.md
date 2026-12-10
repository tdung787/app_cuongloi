# PCTT Cường Lợi – app mobile (Flutter)

App cho người dân xã Cường Lợi (Thái Nguyên) xem cảnh báo thiên tai, thời tiết, bản đồ nguy cơ, tin tức và gửi phản ánh. Đây là bản điện thoại của phần công khai trên https://pcttcuongloi.girc.edu.vn. Không có đăng nhập, không có phần quản trị.

## Nguồn sự thật

- `docs/dac-ta.md` là đặc tả đầy đủ: token màu, chữ, kích thước, thành phần, nội dung từng màn, API, trạng thái, khả năng truy cập. Đọc phần liên quan trước khi làm mỗi màn.
- `docs/design/` là ảnh chụp bản thiết kế (khung 360 × 720):
  - `1-he-thong-thiet-ke/`: màu, chữ, thành phần và trạng thái, thanh tiêu đề, thanh tab.
  - `2-man-hinh/`: 35 màn đã duyệt. Tên tệp bắt đầu bằng số mục trong đặc tả.
  - `3-ban-do/`: màn Bản đồ và cảnh báo vùng nguy hiểm.
- Khi ảnh và đặc tả khác nhau, làm theo đặc tả. Các điểm khác đã biết:
  - Ảnh màn Bản đồ còn ghi "© OpenStreetMap" và màn "mất mạng, bản đồ đã lưu". App dùng Google Maps: logo Google, và khi mất mạng thì vẽ điểm, ranh giới, khu sơ tán đã lưu trên nền trống (mục Ngoại tuyến).
  - Thẻ thời tiết trên Trang chủ: không có dòng ghi chú "Ảnh nền…" trong thẻ. Ảnh nền phủ kín thẻ, có lớp phủ tối để chữ trắng đạt tương phản 4.5:1.
  - "Tình hình hôm nay": tiêu đề một dòng, giờ cập nhật nằm dòng dưới.
  - Ô "Chụp" và "Thư viện" trong form phản ánh: nhãn không xuống dòng.
  - Cỡ chữ 200%: nhãn thanh tab giới hạn ở 1,3 lần.

## Quyết định đã chốt

- Flutter bản ổn định mới nhất, một mã nguồn cho Android và iOS. Ưu tiên Android tầm thấp (2 GB RAM, mạng 3G/4G chập chờn).
- Bản đồ: `google_maps_flutter`. Nền nhạt bằng style JSON, **không dùng Map ID** (Map ID bị tính phí).
- Bản đầu **chưa có thông báo đẩy**: không thêm Firebase Messaging. App tải dữ liệu mới khi mở app, khi quay lại app và khi kéo để tải lại.
- Mục 19 (cảnh báo vùng nguy hiểm): bản đầu chỉ làm phần chạy khi app đang mở. Không làm geofence nền, không xin quyền vị trí "Luôn cho phép".
- Chỉ màn dọc (trừ xem ảnh/video toàn màn hình). Chỉ nền sáng.
- Các quyết định còn "Chờ duyệt" trong đặc tả (màu điểm, bố cục Bản đồ, biểu tượng app, mục 19): làm theo đề xuất trong đặc tả, gom giá trị vào một chỗ để dễ đổi.

## Cách làm

- Kiến trúc theo tính năng: `lib/core/` (theme, mạng, bộ nhớ đệm, tiện ích), `lib/features/<tên>/` (data, domain, presentation).
- Gợi ý thư viện: Riverpod (trạng thái), go_router (điều hướng, deep link), dio (mạng), drift hoặc hive (bộ nhớ đệm), geolocator, permission_handler, image_picker kèm nén ảnh, url_launcher, lucide_icons_flutter. Chọn khác thì ghi lý do.
- Theme: chép đúng token trong đặc tả vào `lib/core/theme/`. Không viết mã màu, cỡ chữ, khoảng cách trực tiếp trong widget.
- Phông Be Vietnam Pro (400, 500, 600, 700) nhúng trong app, không tải qua mạng. Số dùng chữ số đều cột.
- Chữ trên giao diện là tiếng Việt, theo mục "Quy tắc chữ tiếng Việt" trong đặc tả.
- API gốc: `https://pcttcuongloi.girc.edu.vn`. Bản đồ và thời tiết đã có API. Tin, cảnh báo, trang chủ, phản ánh, thư viện ảnh/video là API "Cần thêm": viết interface repository, dùng dữ liệu giả từ tệp JSON trong `assets/fixtures/` đúng theo trường mô tả trong đặc tả, đổi sang API thật khi có.
- Khoá Google Maps truyền qua `--dart-define` và `local.properties`/`Secrets.xcconfig`, không đưa vào git.
- Làm việc trên nhánh hiện tại, không tạo hoặc chuyển nhánh.
- Chỉ làm mã của app. Không sửa máy chủ, không triển khai.

## Mỗi màn xong khi

- Giống ảnh thiết kế trên máy 360 × 720 có thanh 3 nút Android.
- Có đủ trạng thái trong đặc tả: đang tải (khung xương), lỗi, trống, mất mạng có dữ liệu cũ kèm giờ.
- Không vỡ bố cục ở cỡ chữ 200%. Nút chỉ có icon có nhãn cho TalkBack/VoiceOver. Vùng chạm tối thiểu 44.
- `flutter analyze` không có cảnh báo, có widget test cho phần logic chính.
