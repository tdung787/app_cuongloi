# Phát hành app Android

Bản đầu: 1.0.0+1, tên gói `vn.edu.girc.pcttcuongloi`. Đánh dấu từng mục khi xong.

## 1. Khoá ký

Build release đọc `android/key.properties`. Thiếu tệp, thiếu trường hoặc không có keystore thì build dừng và báo lỗi, không tự ký bằng khoá debug.

Tạo keystore, đặt ngoài thư mục dự án:

```sh
mkdir -p ~/khoa-ky
keytool -genkeypair -v -keystore ~/khoa-ky/pctt-cuongloi-tai-len.jks -storetype PKCS12 \
  -keyalg RSA -keysize 4096 -validity 10000 -alias tai-len
```

Lệnh hỏi mật khẩu và tên đơn vị. Đặt mật khẩu chỉ gồm chữ không dấu và số, vì `key.properties` hiểu dấu `\` theo cách riêng. Với PKCS12, mật khẩu khoá trùng mật khẩu keystore.

Tạo `android/key.properties`, ghi đường dẫn đầy đủ (không dùng `~`):

```properties
storeFile=/home/<tên máy>/khoa-ky/pctt-cuongloi-tai-len.jks
storePassword=<mật khẩu>
keyAlias=tai-len
keyPassword=<mật khẩu, trùng storePassword>
```

- [ ] `key.properties`, `*.jks`, `*.keystore` đã nằm trong `.gitignore`. Kiểm lại: `git check-ignore android/key.properties`.
- [ ] Sao lưu keystore và mật khẩu ở hai nơi, không gửi qua chat hay email.
- [ ] Bật Play App Signing khi tạo app trên Play Console. Khoá ở trên là **khoá tải lên**; Google giữ **khoá ký app**. Mất khoá tải lên thì xin Google đặt lại được.

## 2. Khoá Google Maps

Thiếu khoá thì màn Bản đồ không có bản đồ nền. Không phát hành khi chưa có khoá.

- [ ] Trên Google Cloud: bật thanh toán, bật Maps SDK for Android, tạo khoá riêng cho Android.
- [ ] API restrictions: chỉ cho Maps SDK for Android.
- [ ] Application restrictions: chọn Android apps, thêm tên gói `vn.edu.girc.pcttcuongloi` với **cả hai** SHA-1:

| SHA-1 | Lấy ở đâu | Thiếu thì |
| --- | --- | --- |
| Khoá tải lên | `keytool -list -v -keystore ~/khoa-ky/pctt-cuongloi-tai-len.jks -alias tai-len` | Bản APK tự build để thử không có bản đồ |
| Khoá ký của Play App Signing | Play Console, mục App integrity (App signing), dòng SHA-1 của App signing key certificate. Có sau lần tải `.aab` đầu tiên | Bản người dân cài từ CH Play không có bản đồ |

- [ ] Muốn bản thử nghiệm có bản đồ: thêm tên gói `vn.edu.girc.pcttcuongloi.demo` với SHA-1 của khoá đã ký bản đó. Gỡ dòng này khi không dùng nữa.
- [ ] Ghi khoá vào `android/local.properties`: `MAPS_API_KEY=...`, rồi build lại.
- [ ] Đặt cảnh báo chi phí trên Google Cloud.

## 3. Máy chủ phải xong trước

Tình trạng đọc từ bản thật ngày 15/12/2026.

- [ ] **`Idempotency-Key` cho `POST /api/phan-anh`.** App đã gửi header này, mã máy chủ (commit `8484f8c`) chưa xử lý. Chưa có thì mạng chập chờn sẽ tạo phản ánh trùng, vì app tự gửi lại.
- [ ] **Xoá bản tin thử:** "THỬ NGHIỆM – không phải cảnh báo thật" (id 1), "[MẪU] Cảnh báo sạt lở đất cấp 3" (id 14), "[MẪU] Cảnh báo ngập cấp 2" (id 15). Cả ba đã thu hồi hoặc hết hiệu lực nhưng vẫn hiện trong chip Cảnh báo của app.
- [ ] **Xoá 6 thôn [MẪU]** trong `/api/danh-muc`: Xóm Mẫu Bản Chang, Còn Thiếu, Đồng Tâm, Khuổi Củng, Nà Pài, Phiêng Luông. Ngày 14/12 chưa có, ngày 15/12 hiện ngay ở màn chọn thôn của người dùng mới.
- [ ] **Không đổi hay bỏ trường của API sau khi phát hành.** Ngày 15/12 máy chủ bỏ `mua_24h_toi` của `/api/thoi-tiet`, app cũ mất toàn bộ phần thời tiết.
- [ ] **Xoá 3 album ảnh [MẪU]:** "Hiện trạng các điểm sạt lở", "Các điểm ngập úng, ngầm tràn", "Khu sơ tán tập trung của các xóm". 48 tin và 1 video không còn mục nào ghi [MẪU].
- [ ] **Trang chính sách quyền riêng tư** `https://pcttcuongloi.girc.edu.vn/chinh-sach-quyen-rieng-tu`: đang báo 404. CH Play từ chối app nếu trang này không mở được, và nút trong màn Giới thiệu của app cũng trỏ tới đây. Điền các chỗ `[CẦN ĐIỀN]` trong `docs/chinh-sach-rieng-tu.md`, chạy `tool/xuat_chinh_sach.sh`, rồi đưa `docs/chinh-sach-rieng-tu.html` lên đúng địa chỉ này.
- [ ] **Danh bạ địa phương:** `/api/danh-muc` mới có 112, 113, 114, 115. Cần thêm trực ban PCTT xã, Công an xã, Trạm y tế xã.
- [ ] Các mục còn lại ở `docs/api-may-chu.md`, phần "Cần máy chủ sửa" (tên thôn, mức nguy cơ điểm ngập, điểm ngoài ranh giới): nên xong, không chặn phát hành.

## 4. Build

```sh
flutter analyze && flutter test
# APK để cài thử: bản thật arm64, bản thật 32 bit, bản thử nghiệm arm64 (dữ liệu giả)
flutter build apk --release --split-per-abi --target-platform android-arm64
# APK cho máy 32 bit (nhiều máy 2 GB RAM): app-armeabi-v7a-release.apk
flutter build apk --release --split-per-abi --target-platform android-arm
flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define=DU_LIEU_GIA=true
# Gói cho CH Play: build/app/outputs/bundle/release/app-release.aab. Phải có key.properties.
flutter build appbundle --release
```

Khi chưa có keystore mà cần cài thử, thêm `-P ky-debug=true` vào lệnh `build apk`. Cờ này không dùng được cho `.aab`.

**APK ký debug (tên tệp có `ky-debug`):**

- Chỉ để nhóm làm app cài thử. Không phát cho người dân, kể cả qua Zalo: máy đã cài sẽ không nhận được bản cập nhật từ CH Play.
- Phải gỡ ra trước khi cài bản CH Play. Hai bản ký bằng khoá khác nhau nên không cài đè được, và APK thử có versionCode 1001 (armeabi-v7a) hoặc 2001 (arm64-v8a), cao hơn số 1 của bản CH Play. Gỡ app là mất danh sách phản ánh và bản nháp trên máy đó.
- Bản thử nghiệm (dữ liệu giả) có tên gói riêng, đuôi `.demo`, nên cài song song được. Thử xong cũng nên gỡ.

**Build `.aab` riêng,** không chạy cùng lúc với `flutter test` hay lệnh build khác. Ngày 15/12/2026 một lần build `.aab` chạy cùng bộ test bị lỗi, chạy lại một mình thì được (chưa rõ nguyên nhân).

**ABI.** Gói `.aab` phải có đủ ba loại, CH Play tự chọn loại hợp với từng máy:

| ABI | Máy dùng |
| --- | --- |
| `arm64-v8a` | Hầu hết điện thoại hiện nay |
| `armeabi-v7a` | Điện thoại cũ hoặc giá rẻ chạy Android 32 bit, kể cả khi chip là 64 bit |
| `x86_64` | Máy ảo, một số Chromebook |

Đây là mặc định của Flutter, nên `android/app/build.gradle.kts` không khai `abiFilters` và lệnh `build appbundle` không kèm `--target-platform`. Thêm một trong hai là mất ABI.

- [ ] Đủ ABI: `dart run tool/kiem_tra_ban_that.dart <tệp .aab>` in ra cả ba, thiếu thì báo "KHÔNG ĐẠT".
- [ ] Chữ ký đúng khoá tải lên: `keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab`, so SHA-1 với mục 2.
- [ ] Không có dữ liệu giả: `dart run tool/kiem_tra_ban_that.dart <tệp .apk hoặc .aab>` phải báo "Đạt" (mục 7).
- [ ] Không build `.aab` kèm `DU_LIEU_GIA=true`.

## 5. Thử trên máy thật

Dùng bản thật đã ký bằng khoá tải lên. Thử trên ít nhất một máy Android 8 đến 11, một máy Android 12 trở lên, và một máy 2 GB RAM.

- [ ] Gỡ bản cũ trước khi cài. Bản ký khoá khác không cài đè được.
- [ ] Biểu tượng logo xã rõ ở màn hình chính; màn khởi động hiện logo trên nền chàm.
- [ ] Lần mở đầu: chọn thôn bằng vị trí và bằng danh sách; từ chối quyền vị trí rồi vẫn dùng được.
- [ ] Trang chủ, Thời tiết, Tin: có dữ liệu thật, không có mục [MẪU] hay THỬ NGHIỆM. App tự ẩn các mục này (`docs/dac-ta.md`, mục Chặn dữ liệu mẫu), nên vẫn phải kiểm và xoá trên máy chủ.
- [ ] Bản đồ: có nền Google Maps, logo Google không bị che; kéo, phóng, chạm điểm, đổi lớp, tìm thôn.
- [ ] Vị trí ngoài trời và trong nhà: lấy được trong khoảng 30 giây, hoặc báo lỗi rõ ràng.
- [ ] Đứng cách một điểm sạt lở mức Cao dưới 300 m: có dải nhắc.
- [ ] Màn khẩn và âm báo: thử bằng bản thử nghiệm, không phát bản tin thử lên máy chủ thật. Kiểm cả khi máy để chế độ rung.
- [ ] Phản ánh: thống nhất trước với xã, gửi **một** phản ánh thật có ảnh và vị trí, tra lại bằng mã, rồi nhờ cán bộ xoá. Thử thêm: tắt mạng, gửi, bật mạng, kiểm chỉ có một phản ánh trên máy chủ.
- [ ] Mất mạng: mở lại app vẫn thấy dữ liệu cũ kèm giờ.
- [ ] Nút "Gọi khẩn cấp" mở đúng trình gọi. Không bấm gọi 112, 113, 114, 115.
- [ ] Cỡ chữ lớn nhất, TalkBack, tiết kiệm pin.
- [ ] Giới thiệu: phiên bản 1.0.0, mở được trang chính sách quyền riêng tư.

## 6. CH Play

Google hay đổi yêu cầu, nên đọc lại trong Play Console lúc làm.

- [ ] Chốt đơn vị đứng tên tài khoản (UBND xã hay Trường ĐH Nông Lâm). Nên dùng tài khoản tổ chức: tài khoản cá nhân mới phải thử nghiệm kín với nhiều người trong 14 ngày mới được phát hành.
- [ ] Khai app của cơ quan nhà nước (Government apps), chuẩn bị văn bản uỷ quyền của UBND xã.
- [ ] Data safety: chép từ `docs/chinh-sach-rieng-tu.md`, phụ lục A.
- [ ] Nội dung do AI tạo: Google yêu cầu người dùng báo được câu trả lời không phù hợp ngay trong app. App có nút đánh giá "chưa đúng"; cần chốt xem như vậy đã đủ chưa.
- [ ] Phân loại nội dung, đối tượng người dùng, khai không có quảng cáo.
- [ ] Trang giới thiệu: tên, mô tả ngắn, mô tả dài, biểu tượng 512 × 512, ảnh bìa 1024 × 500, ít nhất 2 ảnh màn hình. Logo hiện có chỉ 447 × 447, nên xin xã tệp gốc lớn hơn.
- [ ] Tải `.aab` lên Internal testing trước. Lấy SHA-1 của khoá ký app, thêm vào khoá Maps (mục 2), cài từ CH Play và kiểm bản đồ. Sau đó mới lên Production.
- [ ] Phát hành theo từng phần, ví dụ 20% rồi 100%.

**Mã phiên bản:** `.aab` có versionCode 1, còn APK tách theo ABI có versionCode 1001 (armeabi-v7a) hoặc 2001 (arm64-v8a). Máy đã cài APK thử phải gỡ ra mới cài được bản CH Play (mục 4). Mỗi lần tải lên sau phải tăng số sau dấu `+` trong `pubspec.yaml` (`1.0.1+2`…) và sửa `appVersion` trong `lib/features/about/about_page.dart` cho khớp.

## 7. Bản thật không chứa dữ liệu giả

Dữ liệu giả ở `assets/fixtures/` không khai báo trong `pubspec.yaml`, chỉ được dịch vào mã qua `fixtures.g.dart`. Bản không có cờ `DU_LIEU_GIA=true` loại mã này khi biên dịch. `tool/kiem_tra_ban_that.dart` tìm nội dung từng tệp trong mã đã biên dịch và trong danh sách tệp của gói.

| Tệp trong `assets/fixtures/` | Bản thật | Bản thử nghiệm |
| --- | --- | --- |
| `canh_bao.json` | Không có | Có |
| `danh_muc.json` | Không có | Có |
| `hoi_dap.json` | Không có | Có |
| `phan_anh.json` | Không có | Có |
| `thu_vien_anh.json` | Không có | Có |
| `tin_tuc.json` | Không có | Có |
| `trang_chu.json` | Không có | Có |
| `video.json` | Không có | Có |

Kết quả của hai bản APK arm64 1.0.0+1, ngày 14/12/2026. Chạy lại công cụ cho mỗi bản phát hành.

## 8. Khi làm bản iOS: loại dữ liệu app khỏi sao lưu iCloud

Chưa làm. Trên Android, app đã tắt sao lưu Google. Trên iOS, mọi dữ liệu của app nằm trong `Library/Application Support` (`getApplicationSupportDirectory()` trong `lib/main.dart`), mặc định được sao lưu lên iCloud: thôn đã chọn, danh sách mã phản ánh, bản nháp có họ tên, số điện thoại, ảnh.

- [ ] Trong `ios/Runner/AppDelegate.swift`, trước khi Flutter chạy: tạo thư mục `Application Support` nếu chưa có, rồi đặt `isExcludedFromBackup = true` cho thư mục. Đặt lại ở mỗi lần mở app. Cờ trên thư mục áp dụng cho mọi tệp bên trong, gồm cả bản sao lưu qua máy tính.

```swift
var dir = try FileManager.default.url(
  for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
var values = URLResourceValues()
values.isExcludedFromBackup = true
try dir.setResourceValues(values)
```

- [ ] Không lưu dữ liệu cá nhân bằng `shared_preferences` (`UserDefaults`): tệp đó không loại khỏi sao lưu được. Hiện app không dùng.
- [ ] Kiểm trên máy thật: đọc lại `isExcludedFromBackup` phải là `true`; sao lưu, gỡ app, khôi phục, rồi mở app phải thấy như lần mở đầu.
- [ ] Sửa `docs/chinh-sach-rieng-tu.md`, câu "Trên iPhone, các dữ liệu này có thể nằm trong bản sao lưu iCloud", rồi chạy lại `tool/xuat_chinh_sach.sh`.
