# Đối chiếu API máy chủ với app – đã duyệt

Tài liệu API thật: `docs/api-may-chu.md`. Từ giờ đây là nguồn đúng. `docs/api-hop-dong.md` chỉ còn để tham khảo.

Gốc địa chỉ vẫn là `https://pcttcuongloi.girc.edu.vn/api`. Các đường dẫn trong tài liệu máy chủ (`/trang-chu`, `/canh-bao`…) đều nằm sau `/api`, ví dụ `GET /api/trang-chu`.

Cột "Xử lý":
- **Sửa app**: làm ngay trong đợt này.
- **Máy chủ bổ sung**: app làm phương án tạm như ghi trong bảng, ghi chú `shortcut:` trong mã.

## 1. Khác biệt chung

| Chỗ khác | Hợp đồng cũ | Máy chủ | Xử lý |
|---|---|---|---|
| Bọc danh sách | `data` | `items` (kèm `trang`, `so_trang`, `tong` khi có phân trang) | Sửa app |
| Mã trạng thái | gạch ngang (`dang-hieu-luc`) | bản tin: gạch dưới (`dang_hieu_luc`); phản ánh: gạch ngang (`dang-xu-ly`) | Sửa app |
| Nhãn | app tự đặt | máy chủ gửi kèm `*_nhan` | Sửa app: bỏ qua `*_nhan`, dùng chữ của app |
| Đồng hồ máy chủ | không có | `bay_gio` trong `/trang-chu` và `/canh-bao` | Sửa app: dùng `bay_gio` cho "cập nhật lúc" |
| Giờ hiệu lực bản tin | bắt buộc | `hieu_luc_tu`, `hieu_luc_den` có thể `null` | Sửa app: null nghĩa là không giới hạn |
| Ngày album, video | ngày giờ ISO | chỉ ngày `YYYY-MM-DD` | Sửa app |
| Hỏi đáp | `/api/hoi-dap/*` | `/api/tro-ly/*` | Sửa app |

## 2. Từng API

| API | Chỗ khác | Xử lý |
|---|---|---|
| `/danh-muc` | `xom[{id, ten, diem_thoi_tiet}]` thành `thon: ["tên"]` | Sửa app (xem mục 3.1) |
| | `ten` thành `nhan` trong `loai_phan_anh`, `chuyen_muc`, `so_khan_cap` | Sửa app |
| | thiếu `so_truc_ban` | Máy chủ bổ sung. Trong lúc chờ, app ẩn nút "Gọi trực ban xã" |
| | thừa `anh_toi_da`, `danh_ba` | Sửa app: dùng `anh_toi_da` thay số 4 viết cứng |
| `/trang-chu` | `tinh_hinh` khác hẳn: `cap{sat_lo, ngap}`, `rain{ten, mm}`, `gust{ten, kmh}`, `risk{so_diem, so_thon}`. Thiếu `tieu_de`, `cap_nhat_luc` | Sửa app. Cấp của thẻ lấy cấp cao nhất trong `cap`; câu tiêu đề app tự ghép từ loại và cấp; giờ lấy `danh_gia_luc` |
| | `rain`, `gust`, `risk` có thể `null` | Sửa app: ẩn ô tương ứng |
| | `rain` là mưa 24 giờ **tính cả dự báo**, không phải 24 giờ qua | Sửa app: đổi nhãn cho đúng nghĩa |
| | `risk.so_diem` chỉ đếm điểm ở khu vực đang có cấp; tổng số điểm nằm ở `so_lieu` | Sửa app: hiện số điểm ở khu vực đang có cấp, nhãn ghi rõ nghĩa đó |
| | thiếu `lien_ket_nhanh` | Sửa app: viết cứng 3 liên kết VRAIN, Windy, NCHMF |
| `/canh-bao` | `loai` từ nhãn thành khoá `sat_lo` / `ngap` / `chung` | Sửa app |
| | thiếu `lop_du_bao` | Sửa app: suy từ `loai`. `sat_lo` → lớp `sat_lo`, điểm sạt lở. `ngap` (ngập, lũ quét) → lớp `lu`, điểm ngập, điểm lũ quét **và** điểm sạt lở. `chung` → không có lớp, không bật hộp báo hay màn khẩn |
| | `khu_vuc[{id, ten}]` thành mảng tên. Đây là **tên 7 khu vực điểm đo thời tiết**, không phải tên xóm | Sửa app (xem mục 3.1) |
| | thiếu `toan_xa` | Sửa app: `khu_vuc` rỗng nghĩa là toàn xã |
| | có thêm trạng thái `chua_hieu_luc` | Sửa app (xem mục 3.2) |
| | thứ tự: đang hiệu lực (cấp cao trước), rồi lịch sử 30 ngày, tối đa 30 bản | Sửa app: không tự sắp xếp lại |
| | `mau`, `cap_nhan` | Bỏ qua, dùng token màu của app |
| `/tin-tuc` | `chuyen_muc` từ object thành chuỗi khoá, kèm `chuyen_muc_nhan` | Sửa app |
| | `dang_luc` thành `xuat_ban_luc` | Sửa app |
| | `anh_bia` thành `anh` (luôn có, tin không ảnh thì là ảnh minh hoạ) và `anh_nho` (có thể null) | Sửa app: dùng `anh_nho`, không có thì dùng `anh` |
| | thiếu `luot_xem` | Sửa app: ẩn số lượt xem |
| | thiếu `moi` | Sửa app: tự tính (xem mục 3.4) |
| | `q` phân biệt dấu | Máy chủ bổ sung (tuỳ chọn). App giữ nguyên ô tìm |
| | thừa `tom_tat`, `noi_bat`, `url` | Sửa app: dùng `url` cho nút chia sẻ |
| `/tin-tuc/{slug}` | `noi_dung_html` thành `doan_van` (mảng đoạn văn thuần) | Sửa app (xem mục 3.5) |
| | `tep` thành `tep_dinh_kem`; `loai` từ đuôi tệp thành kiểu MIME | Sửa app: đổi MIME ra nhãn PDF, DOCX… |
| `/thu-vien-anh` | có phân trang (12 album mỗi trang) | Sửa app: tải tiếp khi `trang < so_trang` |
| | `anh_bia` là ảnh gốc, ảnh nhỏ ở `anh_bia_nho` | Sửa app |
| `/thu-vien-anh/{slug}` | `anh[{u, t}]` thành `anh[{url, anh_nho, rong, cao}]` | Sửa app. Dùng `rong`, `cao` để giữ chỗ khung ảnh |
| `/video` | có phân trang; thừa `id`, `anh` | Sửa app |
| `POST /phan-anh` | `mo_ta` thành `noi_dung` | Sửa app |
| | `xom_id` thành `thon` (gửi tên xóm) | Sửa app |
| | thiếu `Idempotency-Key` | Máy chủ bổ sung (**bắt buộc trước khi phát hành**). App vẫn gửi header này |
| | trả về cả bản ghi với `gui_luc` thay cho `{ma, created_at}` | Sửa app: lưu `gui_luc` làm ngày gửi |
| | không được gửi trường `website` (ô bẫy chặn bot) | Sửa app: kiểm tra app không gửi, có test |
| | giới hạn 3 lần/phút, 30 lần/ngày mỗi IP | Sửa app: gửi từ form gặp 429 thì báo ngay; tự gửi từ hàng chờ thì đợi theo `Retry-After` |
| | dung lượng tối đa mỗi ảnh chưa ghi | Máy chủ ghi rõ trong tài liệu |
| `GET /phan-anh/{ma}` | `loai` từ object thành chuỗi kèm `loai_nhan` | Sửa app |
| | `created_at` → `gui_luc`; `xu_ly_luc` → `cap_nhat_luc` | Sửa app |
| | `da-tiep-nhan` → `moi`; `khong-xu-ly` → `tu-choi` | Sửa app. Chữ hiện vẫn là "Đã tiếp nhận", "Không xử lý" |
| `POST /tro-ly/hoi` | xem mục 3.3 | Sửa app |
| `POST /tro-ly/danh-gia` | giống hợp đồng, chỉ khác đường dẫn | Sửa app |
| `GET /ban-do/do-duong` | tính năng mới, chưa có trong đặc tả | Chưa làm, chỉ ghi lại |

## 3. Quyết định chi tiết

### 3.1. Xóm và khu vực

- **Thôn trong `/danh-muc`** trùng cột `ten` của bảng `xom` và thuộc tính `ten` của lớp `xom.geojson`.
  - Xóm của vị trí máy: tìm vùng trong `xom.geojson` chứa vị trí, lấy `properties.ten`. Không dùng `id`.
  - Lưu xóm đã chọn theo tên. Không tìm thấy tên thì coi là ngoài xã.
  - Gửi phản ánh: trường `thon` là tên xóm đã chọn.
- **`khu_vuc` trong bản tin** là tên 7 khu vực điểm đo thời tiết (`/ban-do/thoi-tiet-diem`), không ghép trực tiếp được với xóm.
  - Nếu `/danh-muc` có trường `khu_vuc_cua_thon` (đối tượng `{tên xóm: tên khu vực}`): tìm xóm chứa vị trí, rồi tra khu vực của xóm đó.
  - Chưa có trường này: **phương án tạm**, máy thuộc khu vực của điểm đo gần máy nhất. Ghi `shortcut:`.
  - Điểm thời tiết mặc định của xóm: dùng `khu_vuc_cua_thon` nếu có; nếu không thì điểm đo gần tâm xóm nhất.
- **Toàn xã:** `khu_vuc` rỗng.
- Phải sửa lại logic giai đoạn 8 (vùng nguy hiểm, hộp báo theo khu vực) và phần chọn thôn ở lần mở đầu cho khớp, có test.

### 3.2. Trạng thái `chua_hieu_luc`

- Bản tin đã phát nhưng chưa tới giờ hiệu lực.
- Chỉ hiện trong danh sách Cảnh báo, với nhãn trung tính "Hiệu lực từ HH:mm dd/mm".
- Không vào dải cảnh báo Trang chủ, không bật hộp báo hay màn khẩn.

### 3.3. Trợ lý `/tro-ly/hoi`

- Gửi: `{"cau_hoi": "...", "lich_su": [{"role": "user" | "assistant", "content": "..."}]}`, tối đa 20 mục lịch sử. Đổi từ dạng `{hoi, dap}` cũ.
- Nhận: `{id, tra_loi, nguon: [{so, loai, ten}], che_do: "ai" | "du-phong", danh_ba: [{ten, dien_thoai, tel}]}`.
  - `tra_loi` là văn bản thuần, có số nguồn `[1]` trỏ tới `nguon[].so`. App hiện danh sách nguồn ở cuối câu trả lời.
  - Không có `luc`: app dùng giờ nhận.
  - `che_do: "du-phong"` khi AI tắt: vẫn là câu trả lời bình thường (200), không phải lỗi.
- Thời gian chờ khoảng 90 giây, hiện trạng thái đang trả lời trong lúc chờ.

### 3.4. Nhãn "Mới" của tin

- App tự tính: tin có `xuat_ban_luc` trong vòng 48 giờ so với giờ máy chủ là "Mới".
- Giờ máy chủ lấy từ header `Date` của phản hồi. Không dùng đồng hồ máy.

### 3.5. Nội dung bài `doan_van`

- Bỏ phần hiện HTML, bỏ thư viện `html` khỏi `pubspec.yaml`.
- Hiện từng đoạn bằng `Text`, theo cỡ chữ đã chọn của bài.
- Ảnh trong bài: chỉ có ảnh bìa.

## 4. Dữ liệu giả

Viết lại cả 8 tệp trong `assets/fixtures/` theo đúng dạng máy chủ trong `docs/api-may-chu.md`, để bản thử nghiệm giống bản thật. `FixtureJsonApi` phục vụ đúng đường dẫn mới (`/tro-ly/*`, có phân trang cho thư viện ảnh và video).

## 5. Máy chủ cần bổ sung (không làm trong repo app)

1. `Idempotency-Key` cho `POST /phan-anh`. Bắt buộc trước khi phát hành.
2. `so_truc_ban` trong `/danh-muc`.
3. `khu_vuc_cua_thon` trong `/danh-muc`.
4. Ghi rõ trong tài liệu: dạng câu trả lời của trợ lý, số ký tự tối đa của câu hỏi, dung lượng tối đa mỗi ảnh.
5. Tuỳ chọn: tìm tin không phân biệt dấu.
