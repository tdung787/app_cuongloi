# Chính sách quyền riêng tư của app PCTT Cường Lợi

> **Bản nháp, chờ UBND xã duyệt.** Các chỗ `[CẦN ĐIỀN: …]` do xã quyết định. Bản đăng lên web là `docs/chinh-sach-rieng-tu.html`, gồm phần 1 đến 9, không có khung này và hai phụ lục (dùng nội bộ). Sửa tệp này rồi chạy `tool/xuat_chinh_sach.sh` để tạo lại.

Áp dụng cho app Android và iOS "PCTT Cường Lợi", phiên bản 1.0.0. Có hiệu lực từ [CẦN ĐIỀN: ngày].

Đơn vị quản lý: UBND xã Cường Lợi, tỉnh Thái Nguyên. Đơn vị thực hiện: Trung tâm Nghiên cứu tin học, Trường Đại học Nông Lâm, Đại học Thái Nguyên.

## 1. Tóm tắt

- App không cần tài khoản, không có quảng cáo.
- Bạn xem cảnh báo, thời tiết, bản đồ và tin tức mà không phải cung cấp thông tin cá nhân.
- App chỉ gửi vị trí, ảnh, họ tên, số điện thoại về xã khi bạn bấm gửi phản ánh. Họ tên, số điện thoại và ảnh không bắt buộc.
- App không theo dõi vị trí khi bạn không mở app.

## 2. Vị trí

App chỉ dùng vị trí khi bạn cho phép và khi app đang mở. Không cho phép thì các phần khác vẫn dùng được.

**Dùng ngay trên máy, không gửi về máy chủ của xã:**

- tìm khu sơ tán gần nhất;
- hiện chấm "vị trí của tôi" trên bản đồ;
- tìm thôn bạn đang đứng;
- báo khi bạn ở gần điểm nguy hiểm hoặc trong thôn có bản tin cảnh báo.

**Gửi về máy chủ của xã:** chỉ khi bạn bấm "Dùng vị trí của tôi" trong form phản ánh rồi gửi phản ánh. App gửi toạ độ nơi bạn đứng lúc lấy vị trí. Bạn có thể ghi địa điểm bằng chữ thay cho toạ độ.

Khi bạn bấm "Chỉ đường", app mở Google Maps và chỉ đưa toạ độ nơi đến. Google Maps dùng vị trí của bạn theo chính sách của Google.

## 3. Phản ánh gửi cho xã

| Thông tin | Bắt buộc | Ghi chú |
| --- | --- | --- |
| Loại sự việc, nội dung mô tả | Có | |
| Vị trí: toạ độ, tên thôn hoặc địa điểm ghi bằng chữ | Cần ít nhất một | |
| Ảnh, tối đa 4 | Không | App nén ảnh và bỏ thông tin ẩn trong ảnh (toạ độ, giờ chụp, loại máy) trước khi gửi |
| Họ tên | Không | |
| Số điện thoại | Không | |

Máy chủ còn lưu địa chỉ IP và tên phần mềm gửi kèm mỗi phản ánh, để chặn thư rác và phá hoại.

**Ai xem được:** cán bộ xã được giao xử lý phản ánh. Khi có phản ánh mới, máy chủ gửi email báo cho các cán bộ này, gồm nội dung và địa điểm, không gồm họ tên và số điện thoại.

**Công khai:** mặc định phản ánh không công khai. Cán bộ xã có thể cho hiện một phản ánh trên bản đồ của xã, khi đó mọi người xem được nội dung, vị trí, ảnh và câu trả lời. Họ tên và số điện thoại không bao giờ hiện công khai. Vì vậy đừng ghi thông tin riêng vào phần nội dung.

**Mã phản ánh:** ai có mã đều xem được loại sự việc, địa điểm, trạng thái và câu trả lời. Mã không cho xem ảnh, họ tên, số điện thoại.

## 4. Trợ lý hỏi đáp

Khi bạn đặt câu hỏi, app gửi câu hỏi cùng tối đa 10 lượt hỏi đáp trước đó trong lần mở app này, để trợ lý hiểu ngữ cảnh. Máy chủ lưu câu hỏi, câu trả lời và đánh giá của bạn (hữu ích hoặc chưa đúng) để cán bộ rà soát, kèm địa chỉ IP đã mã hoá một chiều.

Câu trả lời do mô hình AI tạo, có thể sai. Đừng ghi họ tên, số điện thoại hay thông tin riêng vào câu hỏi. [CẦN ĐIỀN: mô hình AI chạy trên máy chủ của đơn vị thực hiện, hay do bên thứ ba nào cung cấp.]

App không lưu cuộc trò chuyện: tắt app là mất.

## 5. Dữ liệu lưu trên máy của bạn

| Dữ liệu | Giữ đến khi |
| --- | --- |
| Bản nháp và phản ánh chờ gửi, gồm cả họ tên, số điện thoại, toạ độ, ảnh đã nén | Gửi xong hoặc bạn xoá |
| Phản ánh của tôi: mã, loại, nội dung, địa điểm, giờ gửi, ảnh thu nhỏ | Xoá dữ liệu app, gỡ app hoặc đổi máy |
| Thôn đã chọn và các cài đặt | Xoá dữ liệu app, gỡ app hoặc đổi máy |
| Lần báo gần nhất của từng điểm nguy hiểm, mã các bản tin đã báo (để không báo lặp) | Xoá dữ liệu app, gỡ app hoặc đổi máy |
| Tin, cảnh báo, thời tiết, bản đồ đã xem để dùng khi mất mạng | Có bản mới, hoặc xoá dữ liệu app, gỡ app hoặc đổi máy |
| Nhật ký lỗi của máy chủ, không gửi đi đâu | Tự bỏ dòng cũ khi quá 500 KB |

Trên Android, app không cho sao lưu các dữ liệu này vào tài khoản Google và không chuyển chúng sang máy mới. Gỡ app hoặc đổi máy là mất, kể cả bản nháp và phản ánh chưa gửi.

Phản ánh đã gửi vẫn còn ở máy chủ của xã. Bạn ghi lại mã phản ánh thì tra được trạng thái trên máy khác. Gỡ app không xoá phản ánh đã gửi; muốn xoá, xem phần 8.

Trên iPhone, các dữ liệu này có thể nằm trong bản sao lưu iCloud nếu bạn bật sao lưu.

## 6. Bên thứ ba

- **Google Maps** (bản đồ nền): bộ công cụ của Google trong app tự thu thập địa chỉ IP, thông tin máy, một mã định danh ngẫu nhiên riêng của bộ công cụ, số liệu khi gặp lỗi và thao tác kéo, phóng bản đồ. Google dùng để vận hành và cải thiện dịch vụ. Xem [Chính sách quyền riêng tư của Google](https://policies.google.com/privacy).
- **YouTube:** ảnh xem trước của video có thể tải từ máy chủ YouTube, nên Google thấy địa chỉ IP của máy. Bấm vào video thì app mở YouTube.
- **Các trang ngoài** (VRAIN, Windy, Khí tượng Thủy văn): app chỉ mở liên kết, không gửi kèm thông tin của bạn.

App không bán dữ liệu và không dùng dữ liệu để quảng cáo.

## 7. Bảo vệ và lưu giữ

- App gửi dữ liệu tới máy chủ của xã qua kết nối mã hoá (HTTPS).
- Phản ánh được giữ trong [CẦN ĐIỀN: thời hạn].
- Câu hỏi gửi trợ lý được giữ trong [CẦN ĐIỀN: thời hạn].

## 8. Quyền của bạn

Bạn có thể yêu cầu xem, sửa hoặc xoá phản ánh đã gửi. Liên hệ [CẦN ĐIỀN: email, số điện thoại, địa chỉ tiếp nhận] và cho biết mã phản ánh. Xã trả lời trong [CẦN ĐIỀN: số ngày].

Bạn tắt quyền vị trí trong cài đặt của máy bất cứ lúc nào. Gỡ app là xoá dữ liệu app lưu trên máy (phần 5), không xoá phản ánh đã gửi.

## 9. Thay đổi chính sách

Khi đổi nội dung, xã đăng bản mới tại trang này và ghi ngày có hiệu lực.

---

## Phụ lục A. Trả lời sẵn cho mẫu Data safety của CH Play (nội bộ)

Điền ở Play Console, mục App content, Data safety. Phần của Google Maps dựa trên [trang công bố dữ liệu của Maps SDK](https://developers.google.com/maps/documentation/android-sdk/play-data-disclosure) (bản 10/12/2026). Định nghĩa các loại dữ liệu ở [trợ giúp của Google Play](https://support.google.com/googleplay/android-developer/answer/10787469). Google để nhà phát hành tự chọn cách khai, nên người đứng tên tài khoản cần đọc lại trước khi gửi.

**Câu hỏi chung**

| Câu hỏi | Trả lời |
| --- | --- |
| Does your app collect or share any of the required user data types? | Yes |
| Is all of the user data collected by your app encrypted in transit? | Yes |
| Which methods of account creation does your app support? | My app does not allow users to create an account |
| Do you provide a way for users to request that their data is deleted? | Yes, chỉ khi phần 8 đã có địa chỉ liên hệ. Chưa có thì chọn No |
| Privacy policy | `https://pcttcuongloi.girc.edu.vn/chinh-sach-quyen-rieng-tu` (ngày 14/12/2026 trang này còn báo 404) |

**Loại dữ liệu cần khai**

| Loại trên mẫu | Collected | Shared | Tạm thời (ephemeral) | Bắt buộc hay tuỳ chọn | Mục đích | Từ đâu |
| --- | --- | --- | --- | --- | --- | --- |
| Location: Approximate location | Có | Không | Không | Optional | App functionality | Toạ độ trong phản ánh, khi người dùng chỉ cho vị trí gần đúng |
| Location: Precise location | Có | Không | Không | Optional | App functionality | Toạ độ trong phản ánh |
| Personal info: Name | Có | Không | Không | Optional | App functionality | Họ tên trong phản ánh |
| Personal info: Phone number | Có | Không | Không | Optional | App functionality | Số điện thoại trong phản ánh |
| Photos and videos: Photos | Có | Không | Không | Optional | App functionality | Ảnh trong phản ánh |
| App activity: Other user-generated content | Có | Không (xem ghi chú 1) | Không | Optional | App functionality | Nội dung phản ánh, câu hỏi gửi trợ lý |
| App activity: Other actions | Có | Không | Không | Optional | App functionality | Đánh giá câu trả lời của trợ lý |
| App activity: In-app search history | Có | Không | Có (xem ghi chú 2) | Optional | App functionality | Từ khoá tìm tin |
| App activity: App interactions | Có | Có | Không | Required | Analytics | Google Maps: kéo, phóng bản đồ |
| App info and performance: Crash logs | Có | Có | Không | Required | Analytics | Google Maps: lỗi trong bộ công cụ |
| Device or other IDs | Có | Có | Không | Required | Analytics; Fraud prevention, security, and compliance | Google Maps: mã định danh của bộ công cụ. Máy chủ xã: địa chỉ IP kèm phản ánh và câu hỏi |

Ba dòng của Google Maps khai là "Shared" theo hướng khai đủ, vì Google dùng dữ liệu này để cải thiện dịch vụ của họ.

1. Nếu mô hình AI do bên thứ ba cung cấp và bên đó dùng câu hỏi cho việc riêng (ví dụ huấn luyện), đổi ô này thành "Có".
2. Mã máy chủ chỉ dùng từ khoá để trả kết quả. Cần xem nhật ký của web server có ghi lại đường dẫn kèm từ khoá không. Nếu có thì chọn "Không" ở cột tạm thời.

**Không khai** (app không gửi đi): email, tài khoản, địa chỉ nhà, danh bạ, lịch, tin nhắn SMS, âm thanh, tệp, sức khoẻ, tài chính, lịch sử duyệt web, danh sách app đã cài, mã quảng cáo. Vị trí chỉ dùng trên máy (khu sơ tán, báo vùng nguy hiểm) và dữ liệu lưu trên máy (phần 5) không tính là thu thập.

## Phụ lục B. Căn cứ trong mã (nội bộ)

App, ở bản 1.0.0:

| Nội dung | Tệp |
| --- | --- |
| Chỉ 3 chỗ gửi dữ liệu (POST) | `/api/phan-anh`: `lib/features/reports/data/report_repository.dart`; `/api/tro-ly/hoi` và `/api/tro-ly/danh-gia`: `lib/features/assistant/data/assistant_repository.dart` |
| Các trường của phản ánh | `ReportForm.fields()` trong `lib/features/reports/domain/report.dart` |
| Nén ảnh, bỏ EXIF | `lib/features/reports/data/report_photos.dart` |
| Vị trí: chỉ khi app mở, dừng khi chạy nền | `lib/core/location/location_service.dart`, `lib/app.dart` |
| Dữ liệu lưu trên máy | `lib/core/data/user_store.dart`, `lib/core/cache/json_cache.dart`, `lib/core/network/error_log.dart` |
| Quyền Android | `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION`, `VIBRATE`, `INTERNET`, `ACCESS_NETWORK_STATE`. Không có quyền vị trí nền, máy ảnh hay đọc bộ nhớ: chụp và chọn ảnh qua app của máy |
| Tắt sao lưu Google và chuyển máy | `android/app/src/main/AndroidManifest.xml` (`allowBackup`, `fullBackupContent`), `android/app/src/main/res/xml/data_extraction_rules.xml` |

Máy chủ, theo mã ở commit `8484f8c`, đọc ngày 14/12/2026. Chưa xem cấu hình đang chạy:

| Nội dung | Tệp |
| --- | --- |
| Phản ánh lưu IP và tên phần mềm gửi, email báo cán bộ, công khai ảnh | `app/Support/Report/ReportService.php` |
| Tra mã không trả ảnh, họ tên, số điện thoại | `app/Http/Controllers/Api/PhanAnhController.php` |
| Câu hỏi, câu trả lời, IP đã băm | `app/Support/Assistant/Assistant.php`, bảng `tro_ly_hoi_dap` |
| Địa chỉ mô hình AI: biến `TRO_LY_LLM_URL`, mặc định chạy trên chính máy chủ | `config/tro_ly.php` |
| Chưa có lệnh tự xoá phản ánh hay câu hỏi cũ | `routes/console.php` |
