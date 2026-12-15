# Đặc tả thiết kế ứng dụng mobile – PCTT Cường Lợi

Dec 8, 2026 · @tdung787

## Tổng quan

Ứng dụng mobile là bản điện thoại của phần công khai trên [pcttcuongloi.girc.edu.vn](https://pcttcuongloi.girc.edu.vn). App dùng lại hệ thống thiết kế “Áo chàm” và các API đang chạy. Phần quản trị không nằm trong app.

- **Người dùng chính:** người dân xã Cường Lợi (Thái Nguyên). Nhiều người dùng máy Android tầm thấp, mạng 3G/4G chập chờn ở vùng núi, và đọc ngoài trời.
- **Người dùng phụ:** cán bộ xóm và cán bộ xã khi đi hiện trường. Họ cần xem điểm nguy cơ và gửi ảnh nhanh.
- **Việc app phải làm tốt nhất:** báo cảnh báo thiên tai ngay khi có, cho biết nhà mình có nằm gần điểm nguy cơ không, và cho gọi 112 bằng một chạm.

| Chức năng web | Trong app | Ghi chú |
| --- | --- | --- |
| Trang chủ `/` | Có (tab Trang chủ) | Rút gọn: cảnh báo, thời tiết, tình hình hôm nay, tin mới |
| Bản đồ nguy cơ `/ban-do` | Có (tab Bản đồ) | Lớp thiên tai theo giờ, ngày, tuần; 131 điểm sạt lở, khu sơ tán |
| Thời tiết `/thoi-tiet` | Có (tab Thời tiết) | 7 điểm (trung tâm xã, khu vực 1 đến 6) |
| Bản tin, văn bản `/tin-tuc` | Có (tab Tin) | Gộp dự báo, thiên tai, chỉ đạo, báo cáo, hoạt động, cẩm nang |
| Cảnh báo `/canh-bao` | Có, kèm thông báo đẩy | Web đang dùng giao diện cũ |
| Gửi và tra cứu phản ánh `/phan-anh` | Có (tab Thêm) | Chụp ảnh bằng camera, lấy GPS |
| Hỏi đáp trợ lý `/hoi-dap` | Có (tab Thêm) |  |
| Thư viện ảnh, video | Có (tab Thêm) | Ưu tiên thấp |
| Đăng nhập, quản trị `/quan-tri` | Không | Cán bộ dùng web |

## Hệ thống thiết kế “Áo chàm”

App dùng đúng bộ token của web, lấy từ `docs/thiet-ke-canvas/tokens.json` và `resources/css/nguoi-dan.css`. Mọi giá trị người thiết kế cần đã được chép vào tài liệu này; các tệp gốc chỉ để đối chiếu. Giao diện chỉ có nền sáng. Thẻ không đổ bóng và tách khỏi nền bằng viền 1px. Đơn vị bên dưới là px trên web, tương ứng dp (Android) và pt (iOS).

### Màu chủ đạo

| Token | Mã | Dùng cho |
| --- | --- | --- |
| cham-950 | #161E3D | Nền đậm nhất (thanh trên khi cuộn, khung ảnh xem toàn màn hình) |
| cham-900 | #1F2A55 | Nền thanh tiêu đề (header) |
| cham-700 (primary) | #2A3A78 | Nút chính, liên kết, tab đang chọn. Tương phản 10:1 trên nền trắng |
| cham-100 (secondary) | #E4E7F3 | Nền nút phụ |
| cham-50 | #F1F3FA | Nền ô icon, dòng đang chọn, cột “Bây giờ” |
| la-700 | #2D6A4F | Màu nhấn xanh chè: icon phụ, nút trợ lý AI |
| la-50 | #EEF8F0 | Nền nhãn phụ (ngày, tên thôn) |
| base-100 | #FFFFFF | Nền thẻ, ô nhập |
| base-200 | #F3F4F1 | Nền màn hình (màu vải mộc) |
| line | #DCDFD8 | Viền thẻ, đường kẻ |
| ink / ink-2 / muted | #1A1F2E / #3A4152 / #5A6070 | Chữ chính / chữ phụ đậm / chữ phụ. Không dùng xám nhạt hơn muted |
| error | #B42318 | Nút “Gọi khẩn cấp”, chữ lỗi |
| success | #15803D | Khu sơ tán, phản ánh đã xử lý |

### Màu phụ và biểu đồ

| Token | Mã | Dùng cho |
| --- | --- | --- |
| cham-500 | #5566A8 | Đầu lạnh của thanh nhiệt độ |
| cham-200 | #C9D0EC | Chữ phụ trên nền chàm (dòng phụ thanh tiêu đề) |
| la-400 | #74C69D | Vạch dưới mục đang chọn trên nền chàm |
| la-300 | #95D5B2 | Chữ nút hành động trên thông báo ngắn nền tối |
| chart-rain | #A9B6E3 | Cột mưa trên biểu đồ |
| chart-rain-peak | #2A3A78 | Cột mưa từ 5 mm/giờ trở lên |
| chart-temp | #C2410C | Đường nhiệt độ, đầu nóng của thanh nhiệt độ |
| chart-cold | #6941C6 | Rét đậm, rét hại (dưới 13°C) |
| info | #2F5FB3 | Nhãn “Đã tiếp nhận” của phản ánh |
| map-water | #38BDF8 | Sông suối, vùng ngập |
| map-hamlet | #334155 | Ranh giới thôn, nét đứt mảnh |

### Cấp cảnh báo thiên tai

Theo Quyết định 18/2021/QĐ-TTg. Mỗi cấp N (0 đến 3) có 3 token: `cap-N` là màu đặc (chấm, vạch, nhãn đặc), `cap-N-soft` là nền nhạt (nền nhãn, nền dải cảnh báo), `cap-N-ink` là màu chữ đặt trên nền nhạt. Màu đặc cấp 1 và cấp 2 không dùng làm màu chữ.

| Cấp | Tên | Đặc | Nền nhạt | Chữ |
| --- | --- | --- | --- | --- |
| 0 | Bình thường | #16A34A | #E7F5EC | #14532D |
| 1 | Theo dõi | #EAB308 | #FEF6D3 | #713F12 |
| 2 | Nguy cơ cao | #F97316 | #FFEAD8 | #7C2D12 |
| 3 | Rất cao | #DC2626 | #FDE3E1 | #7F1D1D |

### Mức nguy cơ của điểm trên bản đồ

Thang màu điểm hiện tại xung đột với thang cấp cảnh báo. Điểm mức “Cao” đang tô #DC2626, trùng màu cấp 3 “Rất cao”, còn mức “Rất cao” lại tô tím. **Đề xuất (chờ duyệt):** cùng một chữ thì cùng một màu ở cả hai thang.

| Mức nguy cơ điểm | Hiện tại (web) | Đề xuất | Trùng với |
| --- | --- | --- | --- |
| Chưa đánh giá | #64748B | #64748B |  |
| Thấp | #FACC15 | Chấm rỗng: ruột trắng, viền 3 màu #EAB308 | Không trùng (tránh xanh lá của “Bình thường”) |
| Trung bình | #FB923C | #EAB308 | Cấp 1 |
| Cao | #DC2626 | #F97316 | Cấp 2 “Nguy cơ cao” |
| Rất cao | #7E22CE | #DC2626 | Cấp 3 “Rất cao” |

Chấm điểm đường kính 16, có viền trắng ngoài 2 để nổi trên mọi bản đồ nền. Mức “Thấp” dùng chấm rỗng (ruột trắng, viền màu 3), không tô xanh lá, để không bị hiểu là an toàn. “Thấp” và “Trung bình” cùng màu vàng, chỉ khác nhau ở ruột rỗng hay đặc, nên chú giải phải vẽ đúng cả hai kiểu chấm. Hình dạng phân biệt loại điểm, giống web: sạt lở hình tròn, lũ quét hình tam giác, điểm ngập hình thoi. Điểm ngập vẽ một màu #0284C7 như web, không tô theo mức, vì máy chủ chưa có mức nguy cơ cho điểm ngập (12/12/2026: cả 33 điểm đều trống). Giá trị đặt ở `Pending.pointShapes`, `Pending.floodPointColor`. Chú giải luôn ghi rõ “Mức nguy cơ của điểm (theo khảo sát)”, tách khỏi “Cấp độ rủi ro (theo bản tin)”.

Nếu duyệt, web phải đổi theo ở `config/map.php` để hai bên thống nhất. Khi đó 60 điểm sạt lở mức “Cao” sẽ chuyển từ đỏ sang cam. Hiện chưa có điểm nào mức “Thấp” hay “Rất cao”.

Các màu bản đồ khác: ranh giới xã nét đứt #B91C1C, vị trí người dùng #2563EB.

### Chữ

Phông **Be Vietnam Pro** (giấy phép OFL), các độ đậm 400, 500, 600, 700. App phải nhúng phông này vì phông hệ thống trên Android đời cũ hiển thị dấu tiếng Việt kém. Mọi con số dùng chữ số đều cột (tabular).

| Kiểu | Cỡ / dòng (mobile) | Đậm | Dùng cho |
| --- | --- | --- | --- |
| display | 32 / 37 | 700 | Câu tình hình hôm nay |
| h1 | 28 / 34 | 700 | Tiêu đề màn hình |
| h2 | 20 / 28 | 700 | Tiêu đề thẻ lớn, tiêu đề form |
| h3 | 18 / 26 | 600 | Tiêu đề thẻ, tiêu đề tin trong danh sách |
| body-lg | 18 / 29 | 400 | Nội dung bản tin, lời dặn, các bước ứng phó |
| body | 16 / 26 | 400 | Nội dung chung, ô nhập. Cỡ nhỏ nhất cho chữ người dân phải đọc |
| body-sm | 14 / 20 | 400 | Thông tin phụ, nhãn, chữ trong bảng |
| caption | 12 / 16 | 400 | Nguồn, nhãn trục biểu đồ. Cỡ nhỏ nhất |
| temp | 48 / 48 | 600 | Nhiệt độ hiện tại |

App phải theo cỡ chữ người dùng chọn trong cài đặt máy, ít nhất tới 200%.

### Khoảng cách, bo góc, kích thước

- **Lưới 4:** lề màn hình 16, đệm thẻ 16, khoảng giữa thẻ 12, khoảng giữa nút và chip 8.
- **Bo góc:** nhãn và công tắc 8, nút và ô nhập 10, thẻ 16, chấm và ảnh đại diện tròn hẳn.
- **Bóng:** không dùng cho thẻ. Chỉ vật nổi trên bản đồ có bóng nhẹ; bảng trượt từ dưới lên có bóng lớn.
- **Kích thước:** nút và ô nhập cao 44 (nút lớn 52, nút nhỏ 36). Vùng chạm tối thiểu 44 × 44. Icon 20, trong nút 18, trong ô icon 24.
- **Icon:** bộ Lucide, nét 2px, giống web (danh sách ở `app/Support/Ui/Icon.php`). Icon thời tiết động là Meteocons (giấy phép MIT), ở `public/images/thoi-tiet/`.

### Thành phần dùng lại từ web

| Thành phần | Trên web | Cách làm trên app |
| --- | --- | --- |
| Thẻ (card) | `x-ui.card`: nền trắng, viền line, bo 16 | Giữ nguyên |
| Đầu thẻ | `x-ui.card-header`: vạch màu 3px trên cùng, ô icon 32 tô màu, tiêu đề 17/600, nền chuyển từ cham-100 sang trắng | Giữ nguyên. Khi truyền cấp thì vạch và ô icon theo màu cấp |
| Nhãn cấp | `x-ui.cap-badge` | Nền nhạt, chữ đậm theo cấp, có chấm màu đặc |
| Thẻ tin | Ảnh nhỏ bên trái, chuyên mục và ngày phía trên, tiêu đề 2 đến 3 dòng | Giữ nguyên. Tin đăng trong 24 giờ có nhãn “Mới” |
| Khung thời tiết | `x-trang-chu.thoi-tiet`: ảnh nền theo thời tiết, nhiệt độ lớn, 3 ô chỉ số, thẻ Theo giờ / 7 ngày | Giữ nguyên, chiều cao cố định |
| Nút khẩn cấp | Nút đỏ “Gọi khẩn cấp” trên thanh tiêu đề, mở danh sách 112 đến 115 | Luôn có trên thanh tiêu đề mọi màn hình |

### Quy tắc chữ tiếng Việt

Chỉ dùng gạch ngắn “-”. Dùng nháy kép cong “…”. Viết chữ “và”, không viết “&”. Không đặt dấu phẩy trước “và”.

## Thành phần và trạng thái

Các số đo bên dưới dành riêng cho app. Chỗ nào web đã có giá trị thì giữ đúng giá trị đó (nút cao 44, bo 10).

| Thành phần | Kích thước | Màu và kiểu |
| --- | --- | --- |
| Thanh tiêu đề | Cao 56; trên màn Bản đồ cao 48 | Nền cham-900, tên app 15/700 trắng, dòng phụ 12 cham-200. Bên trái là logo xã 32 (quyết định 6) |
| Thanh tab | Cao 64, đã gồm vùng an toàn của điều hướng cử chỉ. Với thanh 3 nút, thanh tab vẫn cao 64 và nằm trên thanh 3 nút | Nền trắng, viền trên line. Icon 24, nhãn 12/500 một dòng. Đang chọn: icon và chữ primary, nền viên thuốc cham-50 sau icon. Chưa chọn: muted |
| Chip | Cao 36, vùng chạm 44. Đệm ngang 12, icon 16, chữ 14/500, bo tròn hẳn | Chưa chọn: nền trắng, viền line, chữ ink. Đã chọn: nền primary, chữ trắng. Chip nổi trên bản đồ có bóng nhẹ |
| Nút chính | Cao 44 (lớn 52, nhỏ 36), đệm ngang 16, chữ 16/600, icon 18 | Nền primary, chữ trắng |
| Nút phụ | Như nút chính | Nền cham-100, chữ cham-900 |
| Nút viền | Như nút chính | Nền trắng, viền line, chữ primary. Ví dụ “Xem tất cả” |
| Nút nguy hiểm | Như nút chính | Nền error, chữ trắng. Chỉ dùng cho gọi khẩn cấp và xoá |
| Nút chữ | Cao 44, đệm ngang 8 | Không nền, chữ primary 16/600 |
| Nút nổi trên bản đồ | 44 × 44, bo 10 | Nền trắng, icon ink 20, bóng nhẹ |
| Ô nhập | Cao 44, ô nhiều dòng tối thiểu 120. Đệm ngang 12, bo 10 | Nền trắng, viền line, chữ 16. Nhãn phía trên 14/500 ink-2, gợi ý phía dưới 12 muted |
| Công tắc | 52 × 32, vùng chạm cả dòng | Bật: primary. Tắt: nền line, núm trắng |
| Thông báo ngắn (snackbar) | Cách thanh tab 8, lề 16, tối đa 2 dòng, hiện 4 giây | Nền cham-950, chữ trắng 14, một nút hành động chữ la-300 |
| Bảng trượt đáy | Mức nửa màn hình và toàn màn hình, tay kéo 36 × 4 | Nền trắng, bo trên 16, bóng lớn |

### Trạng thái tương tác

| Trạng thái | Cách hiển thị |
| --- | --- |
| Nhấn | Nút có nền: tối hơn một bậc (primary thành cham-900, error thành cap-3-ink). Nút và dòng không nền: nền cham-50 |
| Vô hiệu | Nền base-200, chữ muted, viền line. Không làm mờ cả khối bằng độ trong suốt |
| Focus (bàn phím, điều khiển bằng công tắc) | Vòng 2 màu primary, cách mép 2 |
| Ô nhập đang gõ | Viền 2 màu primary |
| Ô nhập lỗi | Viền 2 màu error. Dòng lỗi ngay dưới ô, 14 màu error, có icon cảnh báo 16 |
| Đang gửi | Nút giữ nguyên kích thước, chữ đổi thành vòng xoay 18 kèm “Đang gửi…”, không bấm được lần hai |

### Lỗi trong form phản ánh

App kiểm tra khi bấm “Gửi phản ánh”, không kiểm tra khi đang gõ. Có lỗi thì cuộn tới ô lỗi đầu tiên, và trình đọc màn hình đọc câu lỗi đó.

| Ô | Điều kiện | Câu báo lỗi |
| --- | --- | --- |
| Loại sự việc | Chưa chọn | Chọn loại sự việc. |
| Mô tả | Dưới 10 ký tự | Mô tả thêm một chút, ít nhất 10 ký tự. |
| Vị trí | Không có toạ độ và không ghi địa điểm | Bật vị trí hoặc ghi địa điểm cụ thể. |
| Số điện thoại | Sai định dạng | Số điện thoại chưa đúng, ví dụ 0912345678. |
| Ảnh | Chọn quá 4 ảnh | Chỉ gửi được tối đa 4 ảnh. |
| Cả form | Máy chủ từ chối vì gửi quá nhiều | Bạn vừa gửi nhiều phản ánh. Thử lại sau ít phút. |

### Cỡ chữ lớn (tới 200%)

- **Thanh tiêu đề:** bỏ dòng phụ trước, sau đó cắt tên app bằng dấu “…”. Nút “Gọi khẩn cấp” chuyển thành nút đỏ chỉ có icon, 44 × 44, giữ nhãn đọc cho trình đọc màn hình.
- **Nhãn tab:** phóng tối đa 1,3 lần. Nhấn giữ tab thì hiện nhãn cỡ lớn (Large Content Viewer trên iOS, tooltip trên Android).
- **Thẻ và dòng danh sách:** tự cao lên, không cắt chữ. Ảnh tin chuyển lên trên tiêu đề khi chữ vượt 150%.
- **Số liệu lớn** (nhiệt độ 48) phóng tối đa 1,5 lần.

### Hướng màn hình

**Đề xuất (chờ duyệt):**

- Điện thoại chỉ dùng màn dọc. Ngoại lệ là xem ảnh và video toàn màn hình, được xoay ngang.
- Máy tính bảng dùng cùng bố cục, nội dung rộng tối đa 600 và căn giữa. Màn Bản đồ vẫn tràn toàn màn hình.

## Kiến trúc thông tin và điều hướng

App dùng thanh tab 5 mục dưới đáy thay cho menu ngang 7 mục của web. Mục “Thêm” gom các trang ít dùng, theo thiết kế canvas `Menu_m`.

&#91;embedded content: điều hướng app · 5 tab và các màn hình con\]

Thứ tự cột là thứ tự tab từ trái sang phải. Tab đang chọn: icon và nhãn màu primary, nền viên thuốc cham-50 sau icon. Tab chưa chọn: màu muted. Icon 24, nhãn 12/500. Khi đang có bản tin cấp 2 trở lên, tab Tin hiện chấm đỏ.

| Menu web | Trong app |
| --- | --- |
| Bản đồ nguy cơ | Tab Bản đồ |
| Thời tiết | Tab Thời tiết |
| Bản tin thời tiết, Cảnh báo thiên tai, Văn bản chỉ đạo | Tab Tin, chọn bằng chip chuyên mục |
| Cẩm nang ứng phó, Gửi phản ánh | Tab Thêm |
| Khung trợ lý nổi góc phải | Tab Thêm, mục Hỏi trợ lý AI |
| Gọi khẩn cấp | Nút trên thanh tiêu đề, giữ nguyên |

## Đặc tả từng màn hình

Mọi màn hình có chung thanh tiêu đề màu cham-900, cao 56 (riêng màn Bản đồ cao 48, bỏ dòng phụ, thêm nút tìm kiếm; xem mục Bố cục màn Bản đồ): logo xã 32 bên trái (quyết định 6), chữ “PCTT Cường Lợi” 15/700 và dòng phụ “Thời tiết và cảnh báo” 12/400 màu cham-200. Bên phải luôn có nút đỏ “Gọi khẩn cấp”. Nút này mở bảng trượt gồm 112 Cứu nạn cứu hộ, 113 Công an, 114 Cứu hoả, 115 Cấp cứu y tế; chạm một dòng là gọi ngay. Nền màn hình là base-200, lề 16.

### 1. Trang chủ

Các khối xếp thành một cột, từ trên xuống:

1. **Dải cảnh báo**, chỉ hiện khi đang có bản tin hiệu lực. Nền và chữ theo màu cấp cao nhất. Một dòng gồm tên loại và khu vực, kèm nút “Xem”. Có nhiều bản tin thì ghi “+N bản tin khác”.
2. **Thẻ thời tiết**, giống khung thời tiết trên web. Đầu thẻ là ảnh nền theo thời tiết, ô chọn điểm (Toàn xã, Khu vực 1 đến 6), giờ cập nhật, nhiệt độ 48 và mô tả. Dưới đó là 3 ô Độ ẩm, Gió, Đã mưa, rồi thẻ Theo giờ / 7 ngày. Dải giờ vuốt ngang được, ô “Bây giờ” nền cham-50.
3. **Tình hình hôm nay.** Đầu thẻ tô theo cấp. Khối câu tình hình, rồi 3 dòng: mưa lớn nhất 24 giờ, gió giật mạnh nhất, số điểm nguy cơ sạt lở và lũ quét. Cuối thẻ là ô “Khu sơ tán gần nhất”, có nút chỉ đường dùng vị trí máy.
4. **Bản đồ thu nhỏ**, cao 220. Chỉ là ảnh xem trước; chạm vào thì mở tab Bản đồ.
5. **Tin mới:** 5 tin gần nhất gộp mọi chuyên mục, dạng thẻ tin, kèm nút “Xem tất cả”.
6. **Liên kết nhanh** (VRAIN, Windy…), dạng thẻ vuốt ngang.

Kéo xuống để tải lại toàn bộ màn hình.

### 2. Bản đồ

Bản đồ chiếm trọn màn hình giữa thanh tiêu đề và thanh tab.

- **Trên cùng:** dải chip chọn thiên tai, vuốt ngang được. Chỉ hiện thiên tai có lớp trong `/api/ban-do/du-bao`, theo thứ tự: Sạt lở, Lũ lụt, Lũ quét lũ ống, Cháy rừng, Rét, Nắng nóng, Hạn hán; thiên tai chưa có lớp dự báo thì ẩn chip (12/12/2026: chưa có lũ quét và nắng nóng). Lớp thiên tai máy chủ thêm sau (không thuộc nhóm “Thời tiết”) có chip mang tên của máy chủ, đứng cuối. Mỗi lúc chỉ bật một lớp lưới; chạm lại chip đang chọn thì tắt.
- **Cột nút nổi bên phải**, mỗi nút 44: lớp bản đồ, chú giải, vị trí của tôi, xem toàn xã. Nút tìm kiếm nằm trên thanh tiêu đề (mục 11). Bỏ nút phóng to và thu nhỏ vì đã có thao tác chụm ngón tay.
- **Bảng lớp** trượt từ dưới lên, có 3 thẻ:
  - Thiên tai: các lớp dự báo, mức hiện tại ở bên phải;
  - Nền: bản đồ đường, vệ tinh, địa hình; lớp “Thời tiết hiện tại”; cùng các lớp đối tượng bật bằng công tắc. Danh sách lớp đối tượng lấy từ `/api/ban-do/lop` (lớp geojson: tên, nhóm, bật mặc định), chia nhóm như máy chủ (Hành chính, Điểm nguy cơ, Ứng phó…). Lớp chưa có đối tượng nào thì không bật được. Lớp máy chủ thêm sau vẽ theo `style` của máy chủ;
  - Đầu vào: mưa, mưa 24 giờ, nhiệt độ, độ ẩm, gió, CMI.
- **Chạm vào bản đồ khi đang bật lớp lưới** (không trúng ghim): đánh dấu chỗ chạm và hiện thẻ giá trị của ô tại đó, trên thanh thời gian: tên lớp kèm mức (lớp thiên tai) hoặc số kèm đơn vị (lớp đầu vào), giờ đang xem, tên thôn. Thẻ đổi theo giờ trên thanh thời gian; có nút đóng.
- **Thời tiết hiện tại:** icon và nhiệt độ tại các điểm của `/api/ban-do/thoi-tiet-diem`, bật mặc định như web, vẽ dưới các ghim điểm. Chạm vào thì mở màn Thời tiết ở điểm đó.
- **Thanh thời gian** ở đáy bản đồ, chỉ hiện khi có lớp lưới đang bật. Gồm tên lớp, giờ đang xem và nút phát. Dòng ngày có vạch màu theo mức cao nhất trong ngày. Dòng 24 ô giờ vuốt ngang được. Có tốc độ 1x, 2x, 4x.
- **Chạm vào một điểm** thì mở bảng chi tiết trượt từ dưới lên, kéo được từ nửa màn hình lên toàn màn hình. Với điểm sạt lở, bảng gồm:
  - nhãn mức nguy cơ;
  - taluy, độ dốc, lớp phủ;
  - hiện trạng, đối tượng ảnh hưởng;
  - băng ảnh khảo sát vuốt ngang, chạm vào thì xem toàn màn hình;
  - ghi chú;
  - toạ độ và nút “Sao chép toạ độ” (vĩ độ, kinh độ, 6 chữ số thập phân);
  - nút “Chỉ đường”, mở ứng dụng bản đồ của máy.
- Lớp đang bật, bản đồ nền và vị trí xem cuối được lưu trên máy.
- **Để giai đoạn 2:** 7 lớp vector tile (MVT) của web: hiện trạng sử dụng đất, thổ nhưỡng, độ dốc, độ cao, đường giao thông, sông suối hồ, đới đứt gãy. Bản đầu không vẽ và không liệt kê các lớp này.

#### Bố cục màn Bản đồ

**Đề xuất (chờ duyệt).** Trên màn này thanh tiêu đề thu còn 48 và bỏ dòng phụ. Nút tìm kiếm chuyển lên thanh tiêu đề, cột nút nổi còn 4 nút.

&#91;embedded content: bố cục màn Bản đồ · máy 360 × 720, đơn vị dp\]

Mỗi lúc chỉ mở một bảng trượt (chi tiết điểm, bảng lớp hoặc chú giải), và bảng đó che thanh thời gian. Thanh thời gian có 3 dạng:

| Dạng | Gồm | Cao |
| --- | --- | --- |
| Ẩn | Chưa bật lớp lưới nào | 0 |
| Thu gọn (mặc định) | Tên lớp, giờ đang xem, nút phát, nút mở rộng | 56 |
| Mở rộng | Dòng đầu 44, dòng ngày 32, dòng 24 ô giờ 44, đệm 16 | 136 |

Chiều cao còn lại cho bản đồ trên máy 360 × 720:

| Thanh thời gian | Điều hướng cử chỉ | Thanh 3 nút (48) |
| --- | --- | --- |
| Ẩn | 536 | 488 |
| Thu gọn | 480 | 432 |
| Mở rộng | 400 | 352 |

Khung 720 tính cả thanh trạng thái 24 của máy. Phần còn lại đã trừ thanh tiêu đề 48, dải chip 48 và thanh tab 64. Dải chip nằm nổi trên bản đồ, nên 48 này là phần bản đồ bị dải chip che, không phải một thanh riêng. Vùng an toàn của điều hướng cử chỉ nằm trong thanh tab 64; thanh 3 nút chiếm thêm 48 bên dưới thanh tab. Máy Android rẻ hay dùng thanh 3 nút, nên lấy cột đó làm trường hợp xấu nhất khi vẽ.

### 3. Thời tiết

1. Ô chọn điểm (Toàn xã, Khu vực 1 đến 6), dạng chip vuốt ngang. Điểm chọn được lưu trên máy.
2. Thẻ “Bây giờ”: ảnh nền, nhiệt độ, mô tả, dòng “Ngày mai”, dải 5 giờ tới. Lời nhắc hiện khi mưa to từ 5 mm/giờ hoặc khi rét.
3. Lưới 2 cột gồm 4 ô chỉ số: mưa 24 giờ tới, mưa 24 giờ qua, độ ẩm, gió (mũi tên chỉ hướng gió thổi tới).
4. Biểu đồ mưa và nhiệt độ, chọn 24 giờ / 48 giờ / 3 ngày. Chạm và kéo trên biểu đồ để hiện số liệu từng giờ. Cột mưa màu chart-rain, cột từ 5 mm màu chart-rain-peak, đường nhiệt độ màu chart-temp.
5. Các ngày tới: mỗi dòng có tên ngày, icon, nhiệt độ thấp nhất, thanh nhiệt độ, nhiệt độ cao nhất và lượng mưa.
6. So sánh các điểm: dạng danh sách thẻ, không dùng bảng nhiều cột, vì bảng tràn ngang trên màn 360.

### 4. Tin và cảnh báo

- **Đầu màn hình:** ô tìm kiếm, sau đó là dải chip chuyên mục: Tất cả, Cảnh báo, Dự báo, Chỉ đạo, Báo cáo, Hoạt động, Cẩm nang.
- **Danh sách:** thẻ tin như web (ảnh 96 × 96 bên trái, nhãn chuyên mục, tiêu đề tối đa 3 dòng, giờ đăng và lượt xem). Cuộn xuống thì tự tải thêm, mỗi lần 12 tin.
- **Bản tin cảnh báo** đứng đầu danh sách khi còn hiệu lực. Thẻ có viền trái 4 màu cấp, nhãn cấp, khu vực và thời hạn hiệu lực.
- **Chi tiết tin:**
  - ảnh đầu, tiêu đề h1, ngày đăng;
  - nội dung body-lg;
  - tệp đính kèm, PDF mở bằng trình xem của máy;
  - thanh dưới gồm chia sẻ (bảng chia sẻ của hệ điều hành), cỡ chữ và nút “Nghe bài” dùng giọng đọc của máy.

### 5. Gửi phản ánh

Form một cột, chia 4 nhóm theo web:

1. **Vị trí:** nút “Dùng vị trí hiện tại” (GPS) và ô chọn thôn, xóm. Ô mô tả địa điểm bắt buộc khi không có toạ độ.
2. **Nội dung:** loại sự việc dạng chip chọn một. Có 7 loại: Sạt lở đất đá, Lũ quét lũ ống, Ngập úng, Đường bị chia cắt, Cây đổ điện đứt, Nhà cửa hư hại, Khác. Ô mô tả dài 10 đến 3000 ký tự.
3. **Ảnh hiện trường:** tối đa 4 ảnh, chụp mới hoặc chọn từ thư viện. App nén ảnh trước khi gửi; máy chủ nhận tối đa 10 MB mỗi ảnh.
4. **Liên hệ** (không bắt buộc): họ tên, số điện thoại.

Trên form luôn có dải “Đang nguy hiểm? Gọi 112”. Gửi xong thì hiện mã phản ánh cỡ lớn, kèm nút sao chép. Mã được lưu vào danh sách “Phản ánh của tôi” để xem trạng thái: đã tiếp nhận, đang xử lý, đã xử lý hoặc không xử lý. Bản nháp lưu trên máy, kể cả ảnh.

### 6. Hỏi trợ lý AI

Giao diện trò chuyện: bong bóng câu hỏi màu primary, bong bóng trả lời màu base-200. Có 3 đến 4 câu hỏi gợi ý khi chưa hỏi gì. Dưới mỗi câu trả lời có 2 nút đánh giá (hữu ích / chưa đúng). Ô nhập luôn nằm trên bàn phím.

### 7. Thêm

Danh sách theo thiết kế canvas `Menu_m`:

- dòng đầu “Thôn của bạn”, kèm nút “Đổi”;
- các mục: Gửi phản ánh, Phản ánh của tôi, Hỏi trợ lý AI, Cẩm nang ứng phó, Thư viện ảnh, Video, Cài đặt thông báo, Giới thiệu;
- cuối màn hình là nút đỏ lớn “Gọi trực ban xã”. Nút này chỉ hiện khi xã cung cấp số trực ban.

### 8. Lần mở đầu tiên

App hỏi 3 bước, bước nào cũng bỏ qua được:

1. **Chọn thôn của bạn.**
   - Danh sách xóm lấy từ bảng `xom`, cùng nguồn với ô chọn thôn của form phản ánh. Có ô tìm khi danh sách dài hơn 8 mục.
   - Nút “Dùng vị trí của tôi”: hiện màn xin quyền vị trí (mục 17) ngay lúc bấm. Có quyền thì app tự chọn xóm chứa vị trí máy, dựa trên lớp ranh giới `xom` (hiện có 6 vùng).
   - Vị trí nằm ngoài cả 6 vùng: hiện “Bạn đang ở ngoài xã Cường Lợi” và để người dùng chọn tay.
   - Không chọn trên bản đồ, vì màn hình nhỏ và người dùng lần đầu khó định vị.
2. **Cho phép thông báo.**
3. **Cho phép vị trí,** để tìm khu sơ tán gần nhất. Bước này tự bỏ qua nếu người dùng đã cho phép ở bước 1.

Thôn đã chọn được dùng làm điểm thời tiết mặc định và để lọc thông báo.

### 9. Chi tiết bản tin cảnh báo

Khác chi tiết tin thường: đọc được việc cần làm trong 5 giây đầu. Từ trên xuống:

1. **Dải cấp**, nền cap-N-soft, viền trái 4 màu cap-N. Nhãn cấp đặc (ví dụ “Cấp 2 - Nguy cơ cao”), loại (“Nguy cơ sạt lở đất”) và trạng thái: Đang hiệu lực, Hết hiệu lực hoặc Đã thu hồi. Trạng thái do máy chủ tính và trả về, app không tự tính.
2. **Tiêu đề** h1.
3. **Hiệu lực:** “Từ 14:00 08/12 đến 14:00 09/12”, kèm giờ phát và nguồn “UBND xã Cường Lợi”.
4. **Khu vực:** chip tên thôn. Thôn của người dùng đứng đầu và tô nền cap-N-soft.
5. **Khuyến cáo:** thẻ có đầu thẻ tô theo cấp, nội dung body-lg. Khuyến cáo nhiều dòng thì mỗi dòng là một bước có số thứ tự.
6. **Nội dung** bản tin, body-lg.
7. **Thanh nút cố định ở đáy:** “Xem trên bản đồ” (nút chính, mở tab Bản đồ với lớp thiên tai tương ứng), “Chia sẻ” (nút viền).

Bản tin đã thu hồi: dải cấp chuyển sang nền base-200, chữ muted, dòng “Đã thu hồi lúc 16:30, 08/12”. Nội dung vẫn đọc được.

### 10. Phản ánh của tôi

- **Danh sách** các phản ánh đã gửi từ máy này, mới nhất trước. Mỗi thẻ có mã, loại sự việc, ngày gửi và nhãn trạng thái:
  - Đã tiếp nhận: nền cham-50, chữ info;
  - Đang xử lý: nền cap-1-soft, chữ cap-1-ink;
  - Đã xử lý: nền cap-0-soft, chữ cap-0-ink;
  - Không xử lý: nền base-200, chữ muted.
- **Tên trạng thái:** app dùng “Đã tiếp nhận” ở mọi chỗ (nhãn, mốc thời gian, thông báo đẩy). Web hiện ghi “Mới gửi” (`PhanAnh::TRANG_THAI`) và sẽ đổi theo sau.
- **Dưới tiêu đề:** dòng nhỏ “Danh sách chỉ lưu trên máy này.” App tắt sao lưu Google, nên gỡ app hay đổi máy là mất danh sách; phản ánh vẫn ở máy chủ, tra lại được bằng mã.
- **Đầu danh sách:** ô “Tra cứu mã khác”. Phản ánh đang chờ gửi nằm trên cùng (mục 12).
- **Chi tiết:**
  - mốc thời gian dọc: Đã tiếp nhận, Đang xử lý, Đã xử lý (hoặc Không xử lý). Máy chủ chỉ lưu 2 mốc giờ: mốc “Đã tiếp nhận” lấy giờ gửi, mốc của trạng thái hiện tại lấy giờ cập nhật cuối. Các mốc đã qua ở giữa chỉ hiện tên, không có giờ;
  - thẻ “Trả lời của xã” nền la-50;
  - nội dung đã gửi và địa điểm;
  - ảnh: lấy từ bản lưu trên máy đã gửi, vì API không trả ảnh. Bản nháp và phản ánh chờ gửi giữ ảnh đã nén cỡ gửi được. Gửi thành công thì máy xoá bản đã nén, chỉ giữ bản thu nhỏ (cạnh dài khoảng 400), không giữ bản gốc;
  - khi mở bằng “Tra cứu mã khác” hoặc sau khi cài lại app thì không có ảnh: bỏ hẳn khối ảnh, không để khung trống;
  - không hiện họ tên và số điện thoại, giống web.
- **Trống:** “Bạn chưa gửi phản ánh nào.” kèm nút “Gửi phản ánh”.

### 11. Tìm kiếm và chú giải trên bản đồ

- **Tìm kiếm:**
  - Chạm kính lúp trên thanh tiêu đề thì ô tìm thay chỗ thanh tiêu đề, bàn phím mở ngay. Nút “Huỷ” đóng ô tìm.
  - Gõ từ 2 ký tự. App tìm tên thôn (lớp `xom`, có hay không chữ “Thôn”) và tên, mô tả vị trí, hiện trạng, ghi chú của mọi điểm, không phân biệt dấu. Thôn đứng trước điểm; chọn thôn thì bản đồ vừa khung bao của thôn và bật lớp ranh giới thôn nếu đang tắt. Gõ số hiệu (ví dụ “#122”) thì điểm đó lên đầu. Gõ toạ độ (ví dụ “22.33, 106.14”) thì có dòng “Đến toạ độ …”.
  - Kết quả hiện tối đa 12 dòng, cao 52. Mỗi dòng gồm chấm màu mức nguy cơ, tên điểm và tên lớp (12 muted).
  - Chọn một dòng thì ô tìm đóng, bản đồ bay tới điểm ở mức phóng 17, tự bật lớp nếu đang tắt và mở chi tiết điểm.
  - Không có kết quả: “Không tìm thấy kết quả phù hợp”.
- **Chú giải:** bảng trượt nửa màn hình, mỗi lớp đang bật là một nhóm.
  - Lớp lưới: dải màu theo các mức và đơn vị (lấy từ `muc` và `don_vi` của `/api/ban-do/du-bao`).
  - Lớp điểm: chấm màu theo mức (mức Thấp là chấm rỗng) và hình theo loại, tiêu đề “Mức nguy cơ của điểm (theo khảo sát)”.
  - Lớp đường và vùng: mẫu nét và màu.

### 12. Hàng chờ phản ánh khi mất mạng

- **Bấm Gửi lúc mất mạng:** màn kết quả ghi “Đã lưu phản ánh. App sẽ tự gửi khi có mạng.”, kèm nút “Xem phản ánh của tôi”.
- **Trong “Phản ánh của tôi”:** nhóm “Đang chờ gửi (n)” nằm trên cùng, thẻ nền cap-1-soft. Mỗi thẻ có nút “Gửi ngay” và “Xoá”.
- **Tab Thêm:** mục “Phản ánh của tôi” có số đếm màu cap-1 khi còn phản ánh chờ gửi.
- **Gửi xong:** thông báo trên máy “Đã gửi phản ánh, mã {mã}”. Nếu app đang mở thì hiện thông báo ngắn.
- **Máy chủ từ chối** vì dữ liệu sai: thẻ đổi sang nền cap-3-soft, dòng lỗi và nút “Sửa” mở lại form.

### 13. Cẩm nang ứng phó

Danh sách bài thuộc chuyên mục `huong-dan`, dùng thẻ tin. Chi tiết dùng màn chi tiết tin. Bài đã mở được lưu lại để đọc khi mất mạng, có nhãn “Đã lưu”. Bài đã lưu được gom vào nhóm “Đọc được khi mất mạng” ở đầu danh sách.

### 14. Ảnh và video

Hai thẻ: Ảnh, Video.

- **Ảnh:** lưới 2 cột album, mỗi album có ảnh bìa vuông, tên (2 dòng) và số ảnh. Trong album là lưới 3 cột, khoảng cách 2. Chạm một ảnh thì xem toàn màn hình nền cham-950, vuốt để chuyển ảnh, chụm ngón để phóng.
- **Video:** danh sách thẻ ảnh 16:9 có nút phát, tiêu đề và ngày. Video đều là YouTube (máy chủ chỉ lưu \`youtube\_id\`): ảnh bìa lấy từ YouTube, chạm thì mở ứng dụng YouTube hoặc trình phát YouTube nhúng.

### 15. Cài đặt thông báo

- Dòng “Thôn của bạn”, kèm nút “Đổi”.
- Công tắc:
  - Cảnh báo cấp 2 và 3 (bật; tắt thì hỏi lại “Bạn sẽ không nhận cảnh báo nguy hiểm. Vẫn tắt?”);
  - Cảnh báo cấp 1 (bật);
  - Thu hồi bản tin (bật);
  - Trả lời phản ánh (bật);
  - Tin mới (tắt).
- Khi người dùng đã từ chối quyền thông báo: dải cap-1-soft ở đầu màn hình “Thông báo đang bị tắt trong cài đặt máy”, kèm nút “Mở cài đặt”. Các công tắc chuyển sang vô hiệu.

### 16. Giới thiệu

- Đơn vị quản lý: UBND xã Cường Lợi.
- Đơn vị thực hiện: Trung tâm Nghiên cứu tin học, Trường ĐH Nông Lâm, ĐH Thái Nguyên.
- Phiên bản app.
- Nguồn dữ liệu và giấy phép: Open-Meteo (CC BY 4.0), Meteocons (MIT), Be Vietnam Pro (OFL), bản đồ nền Google Maps.
- Liên kết chính sách quyền riêng tư, bắt buộc khi lên Google Play và App Store.

### 17. Màn xin quyền

Mỗi quyền có một màn giải thích trước hộp thoại của hệ điều hành. Màn gồm icon 32 trong ô 96 nền cham-50, tiêu đề h2, một đoạn body-lg, nút chính “Cho phép” và nút chữ “Để sau”.

| Quyền | Hỏi lúc | Tiêu đề | Đoạn giải thích |
| --- | --- | --- | --- |
| Thông báo | Lần mở đầu, bước 2 | Nhận cảnh báo thiên tai | Khi xã phát cảnh báo sạt lở, lũ quét hay mưa lớn ở thôn của bạn, app báo ngay, kể cả khi bạn không mở app. |
| Vị trí | Bước 1 khi bấm “Dùng vị trí của tôi”, nếu không thì bước 3 | Tìm khu sơ tán gần bạn | App dùng vị trí để chỉ khu sơ tán gần nhất và ghi chỗ xảy ra sự việc khi bạn gửi phản ánh. Vị trí chỉ được gửi đi khi bạn gửi phản ánh. |
| Máy ảnh | Lần đầu bấm “Chụp ảnh” trong form phản ánh | Chụp ảnh hiện trường | Ảnh giúp cán bộ xã thấy rõ sự việc và xử lý nhanh hơn. |

Người dùng đã từ chối hẳn thì nút “Cho phép” đổi thành “Mở cài đặt”.

### 18. Biểu tượng app và màn khởi động

- **Biểu tượng (đã duyệt 14/12/2026):** logo xã “Cường Lợi Ngày Mới” trên nền trắng. Android dùng adaptive icon: lớp nền trắng, lớp hình là logo nằm trọn vùng an toàn 66 dp. iOS có bản 1024.
- **Tên dưới biểu tượng:** “PCTT Cường Lợi”. Một số máy Android cắt tên dài hơn khoảng 12 ký tự, nên có tên ngắn dự phòng “Cường Lợi”.
- **Màn khởi động:** nền cham-900, logo xã ở giữa, là màn khởi động của hệ điều hành nên không có dòng chữ. Android 12 trở lên hiện biểu tượng app; Android 11 trở xuống hiện logo cỡ 96. Màn này không chờ mạng: app hiện ngay dữ liệu đã lưu rồi tải mới ở nền.

### 19. Cảnh báo khi ở gần vùng nguy hiểm

**Đề xuất (chờ duyệt, quyết định 7).** App báo cho người dân khi vị trí của máy nằm trong vùng nguy hiểm, giống cảnh báo vùng nguy hiểm của app PCTT Lào Cai. Vùng nguy hiểm gồm vòng 300 m quanh điểm sạt lở, điểm lũ quét mức Cao, Rất cao, và các khu vực đang có bản tin cảnh báo cấp 2 trở lên.

**Điểm ngập (đã chốt 14/12/2026).** Máy chủ chưa có mức nguy cơ cho điểm ngập, nên:

- Chỉ khi có bản tin loại `ngap` cấp 3 (theo cách đối chiếu dưới đây), điểm ngập chưa có mức mới được tính là điểm nguy hiểm, với bán kính 200 m (`Pending.floodDangerRadius`): máy ở trong vòng thì bật màn khẩn, có dải cảnh báo và vòng trên bản đồ.
- Không có bản tin cấp 3 đó thì điểm ngập không tạo dải nhắc hay vòng.
- Điểm ngập có mức nguy cơ (khi máy chủ bổ sung) theo đúng quy tắc Cao, Rất cao, 300 m như điểm sạt lở.

**Đối chiếu bản tin với điểm (đã chốt 14/12/2026).** Áp chung cho điểm sạt lở, lũ quét và ngập. Áp như nhau cho màn khẩn (cấp 3) và hộp báo (cấp 2). Một điểm được coi là có bản tin khi có bản tin cùng loại thiên tai đang hiệu lực ở thôn chứa vị trí máy **hoặc** ở thôn chứa điểm đó. Nhờ vậy người ở gần ranh giới hai thôn vẫn được báo. Bản tin cho toàn xã áp cho mọi thôn. App không dùng cờ `ngoai_ranh_gioi` của máy chủ ở bất kỳ chỗ nào.

Hộp báo cấp 2 bật trong hai trường hợp: máy ở trong thôn có bản tin (không cần ở gần điểm nào), hoặc máy ở trong vòng của điểm có bản tin: 300 m với điểm Cao, Rất cao, 200 m với điểm ngập chưa có mức. Bản tin cấp 2 không biến điểm ngập thành điểm nguy hiểm: chỉ có hộp báo, không có dải nhắc hay vòng trên bản đồ.

**Bản tin cấp 3 không rõ loại (đã chốt 15/12/2026).** Bản tin cấp 3 đang hiệu lực mà `loai` bị thiếu hoặc không phải `sat_lo`, `ngap`, `chung`:

- Bật hộp báo một lần trên mỗi máy khi bản tin phủ thôn chứa vị trí máy (hoặc cho toàn xã và máy ở trong xã). Tiêu đề là “Cảnh báo thiên tai cấp 3”, dòng dưới là tiêu đề bản tin và khu vực.
- Không bật màn khẩn, không có vòng trên bản đồ, không đối chiếu qua thôn của điểm, vì không biết bản tin ghép với loại điểm nào.
- Cấp 2 không rõ loại và bản tin `chung` mọi cấp: chỉ có dải cảnh báo như trước.

**Nhiều bản tin cùng lúc:** mỗi lần một hộp báo, cấp cao trước. Đóng hộp này thì tới bản tin chưa báo tiếp theo.

**Tiêu đề (đã chốt 14/12/2026).** Máy nằm trong thôn có bản tin, hoặc bản tin cho toàn xã và máy ở trong xã: hộp báo ghi “Bạn đang ở trong vùng cảnh báo”, màn khẩn ghi loại thiên tai. Chỉ khớp qua thôn của điểm: cả hai ghi “Bạn đang ở gần vùng cảnh báo”, dòng dưới là loại thiên tai và tên thôn có bản tin.

Bản đầu chỉ làm phần báo khi app đang mở: dải nhắc trên Trang chủ và Bản đồ, và màn khẩn khi người dùng đang dùng app. Phần chạy nền (geofence, thông báo trên màn khoá) để giai đoạn 2, cùng thông báo đẩy.

| Tình huống | Cách báo |
| --- | --- |
| Trong vòng 300 m của điểm Cao hoặc Rất cao, không có bản tin đang hiệu lực | Chỉ hiện dải nhắc trên màn Bản đồ và Trang chủ khi mở app. Không gửi thông báo, để người dân không bị báo mỗi lần đi ngang điểm khảo sát |
| Trong thôn có bản tin cấp 2 đang hiệu lực, hoặc trong vòng 300 m của điểm có bản tin cấp 2 cùng loại thiên tai ở thôn của điểm (200 m với điểm ngập chưa có mức) | Bản đầu: hộp báo trong app kèm âm báo, mỗi bản tin một lần trên mỗi máy. Giai đoạn 2: thông báo đẩy trên kênh “Cảnh báo cấp 2 và 3”, kèm âm báo |
| Trong thôn có bản tin cấp 3 đang hiệu lực nhưng không rõ loại | Hộp báo “Cảnh báo thiên tai cấp 3” kèm âm báo, mỗi bản tin một lần trên mỗi máy. Không bật màn khẩn |
| Trong vòng 300 m của điểm có bản tin cấp 3 cùng loại thiên tai, ở thôn của máy hoặc thôn của điểm (200 m với điểm ngập chưa có mức) | Màn khẩn toàn màn hình, âm báo và rung lặp lại |

Mỗi điểm chỉ báo tối đa một lần trong 6 giờ. Khu vực của vị trí lấy từ lớp ranh giới `xom`, cùng cách làm với nút “Dùng vị trí của tôi”.

**Màn khẩn toàn màn hình**

- Nền cap-3, chữ trắng. Không có thanh tiêu đề và thanh tab.
- Nội dung từ trên xuống: nhãn “Cấp 3 - Rất cao”, tiêu đề (loại thiên tai, hoặc “Bạn đang ở gần vùng cảnh báo” kèm loại thiên tai và tên thôn), dòng khoảng cách (“Bạn đang cách điểm sạt lở #122 khoảng 150 m”), giờ hiệu lực, tối đa 3 việc cần làm ngay lấy từ khuyến cáo của bản tin.
- Nút từ trên xuống: “Gọi 112” nút lớn 52 nền trắng chữ cap-3-ink; “Chỉ đường tới khu sơ tán gần nhất”; “Tắt âm báo”; “Tôi đã an toàn” để đóng màn.
- Âm báo và rung lặp tới khi người dùng bấm một nút, tối đa 60 giây.
- Mở thẳng từ thông báo, kể cả khi máy đang khoá. Android 14 trở lên chỉ cấp sẵn quyền mở toàn màn hình cho app gọi điện và báo thức; nếu không có quyền này, app hiện thông báo nổi ưu tiên cao, chạm vào mới mở màn khẩn.

**Trên màn Bản đồ**

- Khi bật lớp điểm, quanh điểm Cao và Rất cao có vòng 300 m: nét đứt màu theo mức, nền cùng màu độ mờ 10%. Điểm ngập đang là điểm nguy hiểm có vòng 200 m màu của điểm ngập.
- Vòng chỉ vẽ từ mức phóng 15 trở lên, cho đỡ rối khi nhìn toàn xã. Vòng của các điểm trong 1 km quanh vị trí của tôi thì luôn vẽ.
- Khi vị trí của tôi nằm trong vùng nguy hiểm: dải cảnh báo nổi ngay dưới dải chip, nền và chữ theo cấp, gồm loại thiên tai, tên điểm, khoảng cách, nút “Xem” (mở chi tiết điểm) và nút “Khu sơ tán” (chỉ đường tới khu gần nhất).
- Chấm vị trí của tôi có thêm vòng màu cấp khi đang ở trong vùng nguy hiểm.

**Vị trí chạy nền**

- Cần quyền vị trí “Luôn cho phép”. App chỉ xin quyền này khi người dùng bật mục cảnh báo vùng nguy hiểm, không xin ở lần mở đầu. Màn xin quyền theo mẫu ở mục 17.
- App dùng geofence của hệ điều hành, không theo dõi vị trí liên tục, để đỡ tốn pin. Android cho tối đa 100 vùng, iOS tối đa 20 vùng mỗi app, nên app chỉ đăng ký các vùng gần vị trí hiện tại nhất và đăng ký lại khi người dùng đi xa.
- Vị trí chỉ xử lý trên máy, không gửi lên máy chủ. Chính sách quyền riêng tư và phần khai báo quyền vị trí nền trên Google Play phải ghi rõ lý do này.
- Không cho vị trí nền: app vẫn báo theo thôn đã chọn và vẫn hiện dải nhắc khi mở app.

**Cài đặt thông báo (mục 15) thêm:** công tắc “Cảnh báo khi ở gần vùng nguy hiểm” (mặc định tắt cho tới khi có quyền), khoảng cách báo 200 m, 300 m hoặc 500 m, và công tắc “Âm báo khẩn”.

**Thông báo đẩy thêm loại “Vùng nguy hiểm”:** tiêu đề “Bạn đang ở gần vùng nguy hiểm”; nội dung “{loại điểm} {số hiệu} cách khoảng {khoảng cách}. {Cấp} đến {giờ hết hiệu lực}.”

## Dữ liệu và API

Bản đồ và thời tiết đã có API JSON công khai, app dùng được ngay. Tin tức, cảnh báo, trang chủ và tra cứu phản ánh hiện chỉ trả về HTML, nên cần thêm API mới. Gốc địa chỉ là `https://pcttcuongloi.girc.edu.vn`. API công khai giới hạn 120 lần gọi mỗi phút cho mỗi IP; tile bản đồ giới hạn 2000 lần mỗi phút.

### Đã có

| Endpoint | Trả về | Màn hình |
| --- | --- | --- |
| `GET /api/ban-do/lop` | Khung bao xã, mức phóng tile, 13 lớp kèm nhãn, nhóm, định dạng (geojson hoặc mvt), số đối tượng, kiểu vẽ, phiên bản | Bản đồ |
| `GET /api/ban-do/lop/{lop}.geojson` | Đối tượng của lớp. Ví dụ `diem-sat-lo` có 131 điểm, mỗi điểm có mức nguy cơ, taluy, lớp phủ, hiện trạng, ghi chú, ảnh | Bản đồ, chi tiết điểm |
| `GET /api/ban-do/tile/{lop}/{z}/{x}/{y}.pbf` | Vector tile cho lớp lớn (sử dụng đất, độ dốc, giao thông…) | Bản đồ |
| `GET /api/ban-do/du-bao` | 13 lớp dự báo kèm kỳ (giờ, ngày, tuần), thang màu, các mức, thời điểm, lớp nhạy cảm | Thanh thời gian, chú giải |
| `GET /api/ban-do/du-bao/luoi.geojson` | Lưới 11.082 ô | Lớp lưới |
| `GET /api/ban-do/du-bao/{ky}/{khoa}.json` | Giá trị từng ô theo thời điểm | Lớp lưới |
| `GET /api/ban-do/thoi-tiet-diem` | 7 điểm: nhiệt độ, tình trạng, icon, mưa | Nhãn nhiệt độ trên bản đồ |
| `GET /api/thoi-tiet?diem={id}` | Hiện tại, từng giờ, mưa 24 giờ tới, ngưỡng mưa, nguồn Open-Meteo | Thời tiết, trang chủ |
| `POST /hoi-dap/hoi` | Trả JSON. Gửi `cau_hoi` và `lich_su` | Trợ lý |
| `POST /hoi-dap/danh-gia` | Gửi `id` và `danh_gia` (1 hoặc -1) | Trợ lý |

Hai endpoint hỏi đáp nằm trong nhóm web nên đòi CSRF token. App cần bản sao của chúng ở `/api`.

### Cần thêm

| Endpoint đề xuất | Nội dung | Dùng lại từ |
| --- | --- | --- |
| `GET /api/trang-chu` | Bản tin cảnh báo hiệu lực, tình hình hôm nay, liên kết nhanh | `HomeController`, `BanTinCanhBao::active()` |
| `GET /api/canh-bao` | Bản tin đã phát: loại, cấp 0 đến 3, tiêu đề, nội dung, khuyến cáo, khu vực, hiệu lực từ và đến, giờ phát (`phat_luc`), giờ thu hồi (`thu_hoi_luc`), nguồn (cố định “UBND xã Cường Lợi”). Trường trạng thái do máy chủ tính: Đang hiệu lực, Hết hiệu lực, Đã thu hồi. App không tự tính theo đồng hồ máy, vì máy rẻ hay sai giờ. Không trả bản nháp chờ duyệt | `PublicWarningController`, `BanTinCanhBao::active()` |
| `GET /api/tin-tuc?chuyen-muc=&q=&trang=` | Danh sách tin, mỗi trang 12 tin, có ảnh bìa | `PublicContentController::news` |
| `GET /api/tin-tuc/{slug}` | Nội dung HTML đã lọc, ảnh, tệp đính kèm | `PublicContentController::article` |
| `GET /api/thu-vien-anh` | Album đã xuất bản: tiêu đề, mô tả, ngày, ảnh bìa, số ảnh | `PublicContentController::albums`, model `AlbumAnh` |
| `GET /api/thu-vien-anh/{slug}` | Ảnh trong album, mỗi ảnh có bản gốc và bản thu nhỏ | `PublicContentController::album` |
| `GET /api/video` | Tiêu đề, mô tả, ngày, `youtube_id` | `PublicContentController::videos`, model `Video` |
| `POST /api/phan-anh` | Nhận form phản ánh, trả về mã | `PublicReportController::store` |
| `GET /api/phan-anh/{ma}` | Mã, loại, trạng thái (Đã tiếp nhận, Đang xử lý, Đã xử lý, Không xử lý), giờ gửi (`created_at`), giờ cập nhật cuối (`xu_ly_luc`), trả lời của xã, mô tả địa điểm. Không trả ảnh, họ tên, số điện thoại, giống trang tra cứu trên web | `PublicReportController::lookup` |
| `GET /api/danh-muc` | Thôn, xóm, loại phản ánh, chuyên mục tin, số khẩn cấp, số trực ban | Bảng `xom`, `PhanAnh::LOAI`, `config/noi_dung.php` |
| `POST /api/thiet-bi` | Đăng ký mã thông báo đẩy của máy và thôn đã chọn | Mới |

Mã phản ánh gồm 8 ký tự ngẫu nhiên từ bảng 31 ký tự (`PhanAnh::newCode()`, dùng `random_int`), tức khoảng 8,5 × 10¹¹ mã. Trang tra cứu giới hạn 30 lần mỗi phút cho mỗi IP, nên không dò được mã. API vẫn không trả ảnh, để giữ đúng phạm vi của web.

### Chống lạm dụng form phản ánh

Trên web, form phản ánh được bảo vệ bằng dấu thời gian `_stamp`, ô bẫy `website`, câu hỏi kiểm tra và giới hạn 3 lần mỗi phút, 30 lần mỗi ngày cho mỗi IP. App không hiển thị được câu hỏi kiểm tra kiểu web. Thay vào đó cần xác thực thiết bị: Play Integrity trên Android, App Attest trên iOS. Giới hạn theo IP và bộ kiểm tra ảnh `SecureUploader` giữ nguyên.

### Bộ nhớ đệm trên máy

| Dữ liệu | Giữ bao lâu | Làm mới khi |
| --- | --- | --- |
| Danh sách lớp, lớp geojson | Theo `version` của lớp | `version` trong `/api/ban-do/lop` đổi |
| Thời tiết | 10 phút | Mở lại màn hình hoặc kéo để tải lại |
| Dự báo lưới | Theo `phien_ban` | `phien_ban` đổi |
| Tin, cảnh báo | 2 phút | Nhận thông báo đẩy thì tải lại ngay |
| Ảnh | Theo header HTTP |  |

## Trạng thái, ngoại tuyến, thông báo đẩy, khả năng truy cập

Khi mất mạng, app vẫn phải hiện được cảnh báo gần nhất, các điểm nguy cơ, khu sơ tán và số khẩn cấp. Đây là lúc người dân cần app nhất.

### Trạng thái màn hình

| Trạng thái | Cách hiển thị |
| --- | --- |
| Đang tải | Khung xương (skeleton) đúng hình thẻ, màu base-200. Không dùng vòng xoay toàn màn hình |
| Trống | Khối nền base-200, chữ muted, câu nói rõ chưa có gì. Ví dụ: “Văn bản báo cáo sẽ được đăng tại đây.” |
| Lỗi mạng, có dữ liệu cũ | Hiện dữ liệu cũ, kèm dải nền cap-1-soft: “Không có mạng. Đang xem dữ liệu lúc 13:07, 08/12.” |
| Lỗi mạng, chưa có dữ liệu | Câu báo lỗi và nút “Thử lại” |
| Lỗi máy chủ (5xx) | Như lỗi mạng. Ghi lại lỗi để gửi về sau |
| Quá giới hạn (429) | Đợi theo header `Retry-After` rồi tự thử lại. Không báo lỗi cho người dùng |

Mọi số liệu thời tiết và cảnh báo luôn kèm giờ cập nhật.

### Phản hồi thiếu trường

- Trường không bắt buộc bị thiếu hoặc sai kiểu: chỉ ẩn phần hiển thị trường đó, không hiện số 0 hay chữ thay thế. Phần còn lại của màn vẫn hiện.
- Chỉ báo “Chưa tải được dữ liệu” khi thiếu trường cốt lõi. Danh sách trường cốt lõi của từng endpoint nằm trong `docs/api-may-chu.md`, mục “Trường cốt lõi”.
- Danh sách có vài mục hỏng: bỏ mục hỏng, giữ mục còn lại. Riêng bản tin cảnh báo: nếu mục hỏng có thể đang hiệu lực và không còn bản tin hiệu lực nào khác thì báo lỗi, không được hiện như thể không có cảnh báo.
- Bản tin thiếu hoặc sai khu vực: coi là toàn xã khi xét cảnh báo, màn khẩn; dòng khu vực thì ẩn.

### Chặn dữ liệu mẫu trong bản thật

Máy chủ thật còn các mục dùng để thử. Bản thật bỏ mọi thôn, bản tin, tin, album, video có tên hoặc tiêu đề chứa **“[MẪU]”**, **“[THỬ NGHIỆM]”** hoặc **“THỬ NGHIỆM”** viết hoa toàn bộ. So khớp có phân biệt hoa thường, nên “Trồng thử nghiệm giống lúa mới” vẫn hiện.

- Bỏ ngay khi nhận phản hồi: trước khi lưu bộ nhớ đệm, trước khi xét dải cảnh báo, hộp báo và màn khẩn. Dữ liệu đã lưu từ phiên bản cũ cũng được lọc khi đọc lại.
- Mở thẳng liên kết tới một tin hay album mẫu thì báo như mục không còn.
- Máy đang chọn một thôn mẫu thì coi như chưa chọn thôn.
- Không bỏ tên mẫu trong danh sách khu vực của một bản tin thật: danh sách rỗng có nghĩa là toàn xã.
- Bản thử nghiệm (`DU_LIEU_GIA=true`) không lọc.
- Mục có trường `la_du_lieu_mau` (true hoặc false) thì theo trường này, không so tên. Máy chủ chưa có trường này, đã đề nghị trong `docs/api-may-chu.md`.
- Hệ quả: tiêu đề thật viết hoa toàn bộ có chữ “THỬ NGHIỆM” vẫn bị ẩn.

Đây là lưới chặn phụ. Dữ liệu mẫu vẫn phải được xoá khỏi máy chủ trước khi phát hành.

### Ngoại tuyến

- **Lưu sẵn trên máy:** lớp ranh giới xã, xóm, điểm sạt lở, điểm lũ quét, điểm ngập, khu sơ tán; bản tin cảnh báo gần nhất; số khẩn cấp.
- **Bản đồ nền** Google không lưu được để dùng khi mất mạng. Khi mất mạng, app vẽ các điểm, ranh giới xóm và khu sơ tán đã lưu trên nền trống, ẩn lớp dự báo và hiện dải “Không có mạng. Bản đồ nền không tải được”.
- **Phản ánh gửi lúc mất mạng** được xếp hàng chờ, kèm ảnh. Có mạng lại thì app tự gửi, rồi báo mã phản ánh.

### Thông báo đẩy

**Để giai đoạn 2.** Bản đầu của app chưa có thông báo đẩy. App tải bản tin mới khi mở app, khi quay lại app và khi kéo để tải lại. Phần dưới đây là đặc tả cho giai đoạn 2.

| Loại | Khi nào | Mức ưu tiên |
| --- | --- | --- |
| Bản tin cảnh báo cấp 2 và 3 | Xã phát bản tin có khu vực chứa thôn của người dùng | Cao. Kênh riêng trên Android, âm thanh riêng; trên iOS là Time Sensitive |
| Bản tin cảnh báo cấp 1 | Như trên | Thường |
| Thu hồi bản tin | Xã thu hồi bản tin | Thường |
| Trả lời phản ánh | Trạng thái phản ánh của máy này đổi | Thường |
| Tin mới | Người dùng tự bật trong Cài đặt thông báo | Thấp, mặc định tắt |

Chạm vào thông báo thì mở thẳng bản tin hoặc phản ánh đó. Việc gửi thông báo đẩy nên gắn vào cùng chỗ đang gửi Zalo OA khi phát cảnh báo (`WarningController`, job `GuiTinZalo`).

Nội dung thông báo theo từng loại. Tiêu đề tối đa 65 ký tự, thân tối đa 110 ký tự (khoảng 2 dòng). Phần trong ngoặc nhọn lấy từ dữ liệu.

| Loại | Tiêu đề | Thân |
| --- | --- | --- |
| Cảnh báo cấp 1 đến 3 | Cấp {cấp} - {tên cấp}: {loại}. Ví dụ: “Cấp 3 - Rất cao: Nguy cơ sạt lở đất” | {Khu vực}. Hiệu lực đến {giờ ngày}. {Câu đầu của khuyến cáo} |
| Thu hồi bản tin | Đã thu hồi cảnh báo: {loại} | Bản tin phát lúc {giờ ngày} không còn hiệu lực. |
| Phản ánh đổi trạng thái | Phản ánh {mã}: {trạng thái mới} | {Câu đầu của trả lời từ xã}, hoặc “Chạm để xem chi tiết.” khi chưa có trả lời |
| Phản ánh chờ đã gửi (thông báo trên máy) | Đã gửi phản ánh | Mã phản ánh của bạn là {mã}. |
| Tin mới | {Chuyên mục} | {Tiêu đề tin} |

### Khả năng truy cập

- Độ tương phản chữ tối thiểu 4,5:1. Bộ màu đã đạt: primary 10:1 trên nền trắng, muted 6:1 trên base-200.
- Cấp cảnh báo không chỉ báo bằng màu. Luôn kèm chữ “Cấp 2 - Nguy cơ cao”.
- Mọi nút chỉ có icon phải có nhãn cho TalkBack và VoiceOver.
- Hỗ trợ cỡ chữ tới 200%: thẻ tự cao lên, không cắt chữ.
- Hỗ trợ cài đặt giảm chuyển động: tắt icon thời tiết động và chế độ tự phát của thanh thời gian.
- Ứng dụng chạy mượt trên máy Android RAM 2 GB, màn hình rộng 360.

## Việc cần làm phía máy chủ và câu hỏi mở

Phía máy chủ cần 4 việc trước khi app dùng được toàn bộ màn hình. Bản đồ và thời tiết có thể làm trước vì API đã sẵn.

- [ ] Thêm các endpoint JSON ở mục “Cần thêm”. Mỗi endpoint dùng lại controller đang có, không viết lại nghiệp vụ.
- [ ] Chuyển hỏi đáp và gửi phản ánh sang `/api`, bỏ CSRF, thêm xác thực thiết bị thay cho câu hỏi kiểm tra.
- [ ] Thêm bảng thiết bị (mã thông báo, thôn, nền tảng) và gửi thông báo đẩy qua Firebase Cloud Messaging khi phát hoặc thu hồi bản tin, cùng chỗ đang gửi Zalo.
- [ ] Trả ảnh điểm nguy cơ và ảnh tin ở cỡ thu nhỏ (khoảng 400px) để tiết kiệm dung lượng 3G.

### Quyết định cần chốt trước khi vẽ

Chốt dòng 1 và 2 trước, vì chúng quyết định màu và độ tương phản của màn Bản đồ. Trong lúc chờ, có thể vẽ ngay Trang chủ, Thời tiết, Tin và Gửi phản ánh.

| # | Cần chốt | Đề xuất | Lý do | Trạng thái |
| --- | --- | --- | --- | --- |
| 1 | Bản đồ nền | Google Maps qua Maps SDK (gói google\_maps\_flutter). Nền nhạt bằng style JSON, không dùng Map ID | Giống bản đồ trên web. Maps SDK cho Android và iOS không tính phí lượt tải bản đồ khi không dùng Map ID; dùng Map ID thì tính phí như Dynamic Maps. Có sẵn nền vệ tinh và địa hình. Không lưu được bản đồ nền để dùng khi mất mạng (xem mục Ngoại tuyến). Vẫn cần tài khoản Google Cloud có bật thanh toán và khoá API | Đã duyệt |
| 2 | Màu mức nguy cơ của điểm | Theo bảng ở mục “Mức nguy cơ của điểm trên bản đồ” | Cùng chữ thì cùng màu với cấp cảnh báo, người dân không đọc nhầm “Cao” với “Rất cao” | Chờ duyệt |
| 3 | Bố cục màn Bản đồ trên màn 360 | Theo bản phác ở mục “Bố cục màn Bản đồ”: thanh tiêu đề thu còn 48, tìm kiếm lên thanh tiêu đề, cột nút còn 4 | Bản đồ còn 480 chiều cao trên máy 360 × 720 dùng điều hướng cử chỉ, 432 với thanh 3 nút (thanh thời gian thu gọn) | Chờ duyệt |
| 4 | Hướng màn hình | Điện thoại chỉ dùng màn dọc; máy tính bảng dùng cùng bố cục, rộng tối đa 600 | Bớt một bộ bố cục phải vẽ và kiểm thử | Chờ duyệt |
| 5 | Nền tảng | Flutter, cài từ Google Play và App Store, không dùng PWA | Cảnh báo phải tới được cả máy iOS chưa thêm app vào màn hình chính. Một mã nguồn cho cả Android và iOS; google\_maps\_flutter chạy trên cả hai | Đã duyệt |
| 6 | Biểu tượng app | Logo xã “Cường Lợi Ngày Mới” trên nền trắng, có adaptive icon. Màn khởi động, màn Giới thiệu và thanh tiêu đề (cỡ 32) cùng dùng logo này | Người dân nhận ra ngay app của xã | Đã duyệt |
| 7 | Cảnh báo vùng nguy hiểm theo vị trí | Theo mục 19: vòng 300 m quanh điểm Cao và Rất cao, 200 m quanh điểm ngập khi thôn của máy hoặc của điểm có bản tin ngập cấp 3; màn khẩn toàn màn hình chỉ khi có bản tin cấp 3; dùng geofence của hệ điều hành | Báo đúng người đang ở chỗ nguy hiểm mà không báo mỗi lần đi ngang điểm khảo sát. Quyền vị trí nền bị Google Play và App Store xét kỹ, nên phải có lý do rõ ràng | Chờ duyệt |

### Câu hỏi mở

- **Tên thôn:** điểm thời tiết đang tên “Khu vực 1” đến “Khu vực 6”. Cần tên thôn thật và cách ghép xóm với 7 điểm thời tiết, để bước “Chọn thôn của bạn” chọn được điểm thời tiết mặc định.
- **Khu vực của bản tin:** trường `khu_vuc` của bản tin cảnh báo có khớp được với danh sách thôn không? Nếu không khớp, thông báo phải gửi toàn xã.
- **Nhãn “Mới gửi” trên web:** đổi thành “Đã tiếp nhận” trong `PhanAnh::TRANG_THAI` để web, app và thông báo đẩy dùng cùng một tên?
- **Giờ từng mốc phản ánh:** bảng `phan_anh` chỉ lưu giờ gửi và giờ cập nhật cuối. Muốn hiện đủ giờ của bước “Đang xử lý” thì phải thêm bảng lịch sử trạng thái.
- **Số điện thoại:** cần số trực ban PCTT xã, Công an xã và Trạm y tế xã cho nút gọi.
- **Tài khoản phát hành:** đơn vị nào đứng tên trên Google Play và App Store (UBND xã hay Trường ĐH Nông Lâm)?
- **Ghi chú AI:** ghi chú “Đánh giá tự động bằng AI…” đang hiện công khai trên cả 131 điểm sạt lở. Có hiện trong app không, hay đợi cán bộ kiểm tra xong?
- **Cán bộ trên app:** có cần chế độ đăng nhập để cán bộ cập nhật điểm nguy cơ tại hiện trường không? Tài liệu này chưa tính phần đó.
