# PCTT Cường Lợi

App điện thoại cho người dân xã Cường Lợi: cảnh báo thiên tai, thời tiết, bản đồ nguy cơ, tin tức, phản ánh.
Đặc tả ở `docs/dac-ta.md`. API của máy chủ ở `docs/api-may-chu.md`, đối chiếu với app ở `docs/doi-chieu-api.md` (`docs/api-hop-dong.md` chỉ còn để tham khảo).

## Khoá Google Maps

Khoá không nằm trong git. Thiếu khoá thì app vẫn chạy; màn Bản đồ báo thiếu khoá và vẽ điểm, ranh giới đã lưu trên nền trống.

- Android: thêm vào `android/local.properties` dòng `MAPS_API_KEY=...` (máy CI có thể đặt biến môi trường `MAPS_API_KEY`).
- iOS: tạo `ios/Flutter/Secrets.xcconfig` với dòng `MAPS_API_KEY = ...`.

Trong Google Cloud, bật "Maps SDK for Android" và "Maps SDK for iOS", giới hạn khoá theo tên gói `vn.edu.girc.pcttcuongloi` (kèm SHA-1 của khoá ký; bản thử nghiệm dùng tên gói `vn.edu.girc.pcttcuongloi.demo`, thêm cả tên này) và bundle id iOS. App dùng style JSON (`assets/map/nen-nhat.json`), không dùng Map ID vì Map ID bị tính phí.

## Chạy và kiểm tra

Các API "Cần thêm" (tin, cảnh báo, trang chủ, phản ánh, thư viện ảnh/video) chỉ dùng dữ liệu giả trong
`assets/fixtures/` khi chạy kèm `--dart-define=DU_LIEU_GIA=true`; không có cờ thì app gọi máy chủ thật, kể cả bản debug.

```sh
flutter run --dart-define=DU_LIEU_GIA=true    # chạy với dữ liệu giả
flutter run                                   # chạy với máy chủ thật
flutter analyze
flutter test                                  # cả ảnh golden
flutter test test/golden_test.dart --update-goldens   # tạo lại ảnh golden
```

Sau khi sửa `assets/fixtures/` thì chạy `dart run tool/gen_fixtures.dart`.

## Build APK

Build release cần khoá ký trong `android/key.properties`, thiếu thì build dừng. Cách tạo khoá và danh sách kiểm tra trước khi phát hành: `docs/phat-hanh.md`.
Chỉ để cài thử khi chưa có khoá: thêm `-P ky-debug=true` vào các lệnh dưới.

Bản thật (không có dữ liệu giả, không đóng `assets/fixtures/`):

```sh
flutter build apk --release --split-per-abi                                # mọi ABI
flutter build apk --release --split-per-abi --target-platform android-arm64   # chỉ arm64-v8a
```

Bản thử nghiệm: dữ liệu giả cho các API "Cần thêm", mã gói `vn.edu.girc.pcttcuongloi.demo` (cài song song với bản thật),
tên "PCTT Cường Lợi (thử)", dải vàng "Bản thử - dữ liệu giả" trên đầu mọi màn:

```sh
flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define=DU_LIEU_GIA=true
```

Hai lệnh cùng ghi ra `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`: chép bản trước ra chỗ khác rồi mới build bản sau.
Bản thử nghiệm trên iOS chưa đổi bundle id và tên app.
