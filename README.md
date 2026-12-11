# PCTT Cường Lợi

App điện thoại cho người dân xã Cường Lợi: cảnh báo thiên tai, thời tiết, bản đồ nguy cơ, tin tức, phản ánh.
Đặc tả ở `docs/dac-ta.md`, hợp đồng API ở `docs/api-hop-dong.md`.

## Khoá Google Maps

Khoá không nằm trong git. Thiếu khoá thì app vẫn chạy; màn Bản đồ báo thiếu khoá và vẽ điểm, ranh giới đã lưu trên nền trống.

- Android: thêm vào `android/local.properties` dòng `MAPS_API_KEY=...` (máy CI có thể đặt biến môi trường `MAPS_API_KEY`).
- iOS: tạo `ios/Flutter/Secrets.xcconfig` với dòng `MAPS_API_KEY = ...`.

Trong Google Cloud, bật "Maps SDK for Android" và "Maps SDK for iOS", giới hạn khoá theo tên gói `vn.edu.girc.pcttcuongloi` (kèm SHA-1 của khoá ký) và bundle id iOS. App dùng style JSON (`assets/map/nen-nhat.json`), không dùng Map ID vì Map ID bị tính phí.

## Chạy và kiểm tra

```sh
flutter run
flutter analyze
flutter test                                  # cả ảnh golden
flutter test test/golden_test.dart --update-goldens   # tạo lại ảnh golden
```
