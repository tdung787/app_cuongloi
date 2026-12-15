# API cho app PCTT Cường Lợi

Gốc địa chỉ: `https://pcttcuongloi.girc.edu.vn/api`. Không cần đăng nhập, không cần CSRF.

## Quy ước chung

- Gửi `Accept: application/json`. Mọi phản hồi, kể cả lỗi, là JSON.
- Thời điểm dạng ISO 8601 có múi giờ (`2026-12-11T15:00:00+07:00`). Ngày dạng `YYYY-MM-DD`.
- Trạng thái do máy chủ tính, app không tự tính theo đồng hồ máy. Phản hồi có `bay_gio` (giờ máy chủ) để hiện "cập nhật lúc".
- Danh sách có phân trang: tham số `trang` (bắt đầu từ 1). Phản hồi gồm `items`, `trang`, `so_trang`, `tong`.

**Lỗi:**

| Mã | Khi nào | Nội dung |
|---|---|---|
| 422 | Dữ liệu gửi lên sai | `{"message": "...", "errors": {"truong": ["câu báo tiếng Việt"]}}`. Hiện câu báo đầu tiên của từng trường |
| 404 | Không có tin, album, mã phản ánh | `{"message": "..."}` |
| 429 | Gọi quá giới hạn | `{"message": "..."}`. Có header `Retry-After` (giây) |
| 503 | Dịch vụ chưa sẵn sàng (ví dụ chưa có dữ liệu đường) | `{"message": "..."}` |

**Giới hạn theo IP:**

| Nhóm | Giới hạn |
|---|---|
| GET chung | 120 lần/phút |
| Ô bản đồ (`.pbf`, lớp dự báo) | 2000 lần/phút |
| Tra cứu phản ánh | 30 lần/phút |
| Gửi phản ánh (chung với form web) | 3 lần/phút, 30 lần/ngày |
| Hỏi trợ lý | theo `config/tro_ly.php` |
| Dò đường | 20 lần/phút |

## Trang chủ, cảnh báo

### `GET /trang-chu`

Phần đầu trang chủ của app.

```json
{
  "bay_gio": "2026-12-11T15:02:10+07:00",
  "canh_bao": [ /* bản tin đang hiệu lực, cùng dạng với /canh-bao */ ],
  "danh_gia_luc": "2026-12-11T15:00:00+07:00",
  "tinh_hinh": {
    "cap": {"sat_lo": 2, "ngap": 0},
    "rain": {"ten": "Nà Mò", "mm": 38.5},
    "gust": {"ten": "Bản Mới", "kmh": 42},
    "risk": {"so_diem": 12, "so_thon": 2}
  },
  "so_lieu": {"sat_lo": 131, "lu_quet": 4, "ngap": 9, "so_tan": 6}
}
```

- `rain`: nơi có lượng mưa 24 giờ lớn nhất, tính cả mưa vừa qua và dự báo 24 giờ tới.
- `gust`: gió giật mạnh nhất trong 24 giờ tới. Có thể là `null`.
- `risk`: số điểm nguy cơ ở các khu vực đang có cấp cảnh báo. Là `null` khi không khu vực nào có cấp.

### `GET /canh-bao`

Trả về bản tin đang hiệu lực (cấp cao trước), rồi đến các bản tin đã phát trong 30 ngày qua (mới trước). Không có bản nháp chờ duyệt.

```json
{
  "bay_gio": "...",
  "items": [{
    "id": 12, "loai": "sat_lo", "loai_nhan": "Nguy cơ sạt lở đất",
    "cap": 2, "cap_nhan": "Cấp 2 – Nguy cơ cao", "mau": "#f97316",
    "tieu_de": "...", "noi_dung": "...", "khuyen_cao": "...",
    "khu_vuc": ["Nà Mò", "Bản Mới"],
    "hieu_luc_tu": "...", "hieu_luc_den": "...", "phat_luc": "...", "thu_hoi_luc": null,
    "nguon": "UBND xã Cường Lợi",
    "trang_thai": "dang_hieu_luc", "trang_thai_nhan": "Đang hiệu lực"
  }]
}
```

`trang_thai` nhận một trong bốn giá trị:

| Giá trị | Nghĩa |
|---|---|
| `dang_hieu_luc` | Đang hiệu lực |
| `chua_hieu_luc` | Đã phát, chưa đến giờ hiệu lực |
| `het_hieu_luc` | Hết hiệu lực |
| `da_thu_hoi` | Đã thu hồi |

## Tin tức, ảnh, video

### `GET /tin-tuc?chuyen-muc=&q=&trang=`

Mỗi trang 12 tin.
- `chuyen-muc`: một khoá chuyên mục (danh sách ở `/danh-muc`) hoặc nhóm `van-ban`.
- `q`: tìm theo tiêu đề và tóm tắt.

Mỗi mục có:
- `slug`, `tieu_de`, `tom_tat`;
- `chuyen_muc`, `chuyen_muc_nhan`, `noi_bat`, `xuat_ban_luc`;
- `anh`: luôn có; tin không có ảnh thì là ảnh minh hoạ theo chuyên mục;
- `anh_nho`: có thể `null`;
- `url`: trang web của tin, để chia sẻ.

### `GET /tin-tuc/{slug}`

Gồm các trường của danh sách, cộng thêm:
- `doan_van`: mảng các đoạn văn. Nội dung là văn bản thuần, không có HTML.
- `nguon`
- `tep_dinh_kem`: mảng `{ten, loai, kich_thuoc, url}`. `url` là PDF thì mở xem trong app được; thêm `?tai=1` để tải về.

### `GET /thu-vien-anh?trang=`

Album đã xuất bản và có ảnh. Mỗi album có: `slug`, `tieu_de`, `mo_ta`, `ngay`, `anh_bia`, `anh_bia_nho`, `so_anh`.

### `GET /thu-vien-anh/{slug}`

Gồm thông tin album như trên, cộng thêm `anh`: mảng `{url, anh_nho, rong, cao}`.

### `GET /video?trang=`

Mỗi video có: `id`, `tieu_de`, `mo_ta`, `ngay`, `youtube_id`, `anh` (ảnh xem trước của YouTube). Nên phát bằng `https://www.youtube-nocookie.com/embed/{youtube_id}`.

## Phản ánh

### `POST /phan-anh`

Gửi dạng `multipart/form-data`.

| Trường | Bắt buộc | Ghi chú |
|---|---|---|
| `loai` | có | khoá trong `loai_phan_anh` của `/danh-muc` |
| `noi_dung` | có | 10 đến 3000 ký tự |
| `thon` | không | tên trong `thon` của `/danh-muc`, được ghép vào đầu mô tả vị trí |
| `vi_tri_mo_ta` | có, nếu không gửi toạ độ | tối đa 255 ký tự |
| `lat`, `lon` | gửi cả hai hoặc không gửi | phải nằm trong xã |
| `ho_ten` | không | tối đa 100 ký tự |
| `so_dien_thoai` | không | `0` hoặc `+84` rồi 9–10 chữ số |
| `anh[]` | không | tối đa 4 ảnh. Máy chủ kiểm tra đúng là ảnh thật và bỏ thông tin vị trí trong ảnh |

Gửi thành công trả **201**:

```json
{"ma": "K7P2QX9M", "loai": "sat-lo", "loai_nhan": "Sạt lở đất, đá", "trang_thai": "moi", "trang_thai_nhan": "Đã tiếp nhận", "vi_tri_mo_ta": "...", "gui_luc": "...", "cap_nhat_luc": null, "tra_loi": null}
```

- App lưu `ma` và bản thu nhỏ của ảnh trên máy, cho màn "Phản ánh của tôi". API tra cứu không trả ảnh.
- Không gửi trường `website`. Đó là ô bẫy chặn bot: có trường này thì máy chủ từ chối.
- Chưa có xác thực thiết bị (Play Integrity, App Attest). Hiện chỉ giới hạn theo IP.

### `GET /phan-anh/{ma}`

Không phân biệt hoa thường. Trả về cùng dạng với phản hồi gửi thành công. Không có ảnh, họ tên, số điện thoại.

| `trang_thai` | `trang_thai_nhan` |
|---|---|
| `moi` | Đã tiếp nhận |
| `dang-xu-ly` | Đang xử lý |
| `da-xu-ly` | Đã xử lý |
| `tu-choi` | Không xử lý |

- `cap_nhat_luc`: lần đổi trạng thái gần nhất. Máy chủ chưa lưu giờ của từng bước.
- `tra_loi`: câu trả lời của xã, có thể `null`.

## Danh mục

### `GET /danh-muc`

Dữ liệu ít thay đổi. Nên lưu trên máy và tải lại mỗi ngày.

```json
{
  "thon": ["Xóm Nà", "..."],
  "loai_phan_anh": [{"khoa": "sat-lo", "nhan": "Sạt lở đất, đá"}, ...],
  "anh_toi_da": 4,
  "chuyen_muc": [{"khoa": "thoi-tiet", "nhan": "Dự báo thời tiết"}, ...],
  "so_khan_cap": [{"so": "112", "nhan": "Cứu nạn, cứu hộ"}, ...],
  "danh_ba": [{"ten": "...", "don_vi": "...", "dien_thoai": "...", "ghi_chu": null}, ...]
}
```

## Trợ lý hỏi đáp

### `POST /tro-ly/hoi`

- **Gửi:** JSON `{"cau_hoi": "...", "lich_su": [{"role": "user" | "assistant", "content": "..."}]}`. Câu hỏi tối đa 500 ký tự, lịch sử tối đa 20 lượt.
- **Nhận:** giống trang hỏi đáp trên web.
- **Thời gian chờ:** mô hình có thể trả lời chậm vài chục giây, nên đặt thời gian chờ khoảng 90 giây.

### `POST /tro-ly/danh-gia`

- **Gửi:** JSON `{"id": <id câu trả lời>, "danh_gia": 1 | -1}`.
- **Nhận:** `{"ok": true | false}`.
- **Điều kiện:** chỉ đánh giá được trong vòng 1 ngày, và phải gửi từ cùng IP với lúc hỏi.

## Bản đồ, thời tiết

Các API này đã có từ trước và đang được bản đồ web dùng:

| Endpoint | Nội dung |
|---|---|
| `GET /ban-do/lop` | khung bao xã, các lớp, kiểu vẽ, `version` từng lớp |
| `GET /ban-do/lop/{lop}.geojson` | đối tượng của lớp có `format: geojson` |
| `GET /ban-do/tile/{lop}/{z}/{x}/{y}.pbf` | ô vector của lớp có `format: mvt` |
| `GET /ban-do/du-bao` | các lớp dự báo, các thời điểm, `luoi.phien_ban` |
| `GET /ban-do/du-bao/luoi.geojson` | lưới ô |
| `GET /ban-do/du-bao/{ky}/{khoa}.json` | giá trị từng ô ở một thời điểm (số nguyên, chia cho `thang` của lớp) |
| `GET /ban-do/thoi-tiet-diem` | thời tiết hiện tại ở các điểm đo |
| `GET /thoi-tiet?diem={id}` | thời tiết một điểm: hiện tại, từng giờ, mưa |
| `GET /ban-do/do-duong` | dò đường giữa 2 điểm, xem mục dưới |

### `GET /ban-do/do-duong`

Tìm tối đa 3 tuyến giữa 2 điểm trên mạng lưới đường của xã, tuyến nhanh nhất trước. Máy chủ tự tính, không gọi dịch vụ bản đồ ngoài. Mỗi tuyến có các đoạn đi qua vùng nguy cơ sạt lở Cao, Rất cao tại một giờ.

| Tham số | Bắt buộc | Ghi chú |
|---|---|---|
| `origin[lat]`, `origin[lng]` | có | điểm đầu |
| `destination[lat]`, `destination[lng]` | có | điểm cuối, không trùng điểm đầu |
| `time` | không | giờ cần xét sạt lở, dạng unix (giây). Bỏ trống thì lấy giờ hiện tại |

Ví dụ: `/ban-do/do-duong?origin[lat]=22.32&origin[lng]=106.17&destination[lat]=22.30&destination[lng]=106.20&time=1797066000`

```json
{
  "origin": {"lat": 22.32, "lng": 106.17},
  "destination": {"lat": 22.30, "lng": 106.20},
  "snapped": {
    "origin": {"lat": 22.3201, "lng": 106.1702, "distance_m": 24},
    "destination": {"lat": 22.2998, "lng": 106.1999, "distance_m": 12}
  },
  "routes": [{
    "index": 0, "is_default": true,
    "description": "Đường Nà Mò, Đường không tên",
    "distance_m": 4210, "duration_s": 758,
    "point_count": 96,
    "points": [{"lat": 22.3201, "lng": 106.1702}, ...],
    "geojson": {"type": "LineString", "coordinates": [[106.1702, 22.3201], ...]},
    "viewport": {"low": {"lat": ..., "lng": ...}, "high": {"lat": ..., "lng": ...}},
    "warnings": ["Đi qua vùng nguy cơ sạt lở Cao 0,4 km (giờ 15:00 11/12)"],
    "nodes": [
      {"id": null, "kind": "A", "lat": ..., "lng": ..., "distance_m": 0, "duration_s": 0, "via": null},
      {"id": 57, "kind": "nut", "lat": ..., "lng": ..., "distance_m": 830, "duration_s": 149, "via": "Đường Nà Mò"},
      {"id": null, "kind": "B", "lat": ..., "lng": ..., "distance_m": 4210, "duration_s": 758, "via": "..."}
    ],
    "hazards": [{
      "level": "cao", "label": "Cao", "color": "#dc2626",
      "from_m": 1220, "to_m": 1630, "length_m": 410,
      "coordinates": [[106.18, 22.31], ...]
    }]
  }],
  "landslide_time": 1797066000
}
```

- `snapped`: chỗ trên đường gần điểm đã chọn nhất, nơi tuyến thực sự bắt đầu và kết thúc. Nếu cách quá 200 m thì `warnings` có câu báo.
- `routes` rỗng khi một trong hai điểm không có đường nào ở gần. Khi đó `snapped` là `null` và có `message` để hiện cho người dùng.
- `duration_s`: ước tính theo tốc độ giả định cho từng loại đường. Dữ liệu đường của xã chưa có tốc độ thật hay đường một chiều.
- `nodes`: các ngã rẽ dọc tuyến, từ A đến B. `via` là tên đường đi tới điểm đó. Dùng để vẽ danh sách chặng.
- `hazards`: các đoạn qua ô nguy cơ sạt lở Cao (`cao`) hoặc Rất cao (`rat_cao`). `from_m`, `to_m` tính từ đầu tuyến. Tô `coordinates` bằng `color`.
- `landslide_time`: giờ (unix) của dữ liệu sạt lở đã dùng. Là `null` khi không kiểm tra được; lúc đó `warnings` có câu "Không kiểm tra được nguy cơ sạt lở dọc tuyến.", app nên hiện câu này thay vì báo tuyến an toàn.
- Lỗi: 422 nếu thiếu toạ độ hoặc hai điểm trùng nhau, 503 nếu chưa có dữ liệu đường. Phản hồi không được lưu đệm (`Cache-Control: no-store`).

**Chưa làm**, để giai đoạn 2 theo đặc tả app:
- `POST /thiet-bi`: đăng ký mã thông báo đẩy;
- xác thực thiết bị cho các POST.

## Trường cốt lõi

Trường cốt lõi là trường mà thiếu nó (không có, `null` hoặc sai kiểu) thì app không hiện được mục đó. Mọi trường khác thiếu thì app chỉ ẩn phần hiển thị của trường đó.

- **Trong danh sách** (đường dẫn có `[]`): mục thiếu trường cốt lõi bị bỏ riêng, các mục khác vẫn hiện. Mọi mục đều hỏng thì app báo "Chưa tải được dữ liệu", không báo "chưa có gì".
- **Ngoài danh sách:** app báo "Chưa tải được dữ liệu", hoặc hiện bản đã lưu kèm giờ nếu có.

Bảng này được test đối chiếu với app (`test/tolerance_test.dart`): sửa bảng mà không sửa app, hoặc ngược lại, thì test báo lỗi.

| API | Trường cốt lõi |
|---|---|
| `/api/trang-chu` | `canh_bao`, `canh_bao[].id`, `canh_bao[].cap`, `canh_bao[].trang_thai` |
| `/api/canh-bao` | `items`, `items[].id`, `items[].cap`, `items[].trang_thai` |
| `/api/tin-tuc` | `items`, `items[].slug`, `items[].tieu_de` |
| `/api/tin-tuc/{slug}` | `slug`, `tieu_de`, `doan_van` |
| `/api/thu-vien-anh` | `items`, `items[].slug`, `items[].tieu_de` |
| `/api/thu-vien-anh/{slug}` | `slug`, `tieu_de`, `anh`, `anh[].url` |
| `/api/video` | `items`, `items[].tieu_de`, `items[].youtube_id` |
| `/api/danh-muc` | `thon` |
| `/api/thoi-tiet` | (giờ và nhiệt độ hiện tại, xem dưới) |
| `/api/ban-do/thoi-tiet-diem` | `[].ten` |
| `/api/ban-do/lop` | `layers`, `layers[].key` |
| `/api/ban-do/lop/{lop}.geojson` | `features`, `features[].geometry`, `features[].geometry.type`, `features[].geometry.coordinates` |
| `/api/ban-do/du-bao` | `lop`, `lop[].khoa`, `lop[].ky`, `lop[].thang`, `lop[].muc`, `lop[].muc[].nhan` |
| `/api/phan-anh/{ma}` | `trang_thai` |
| `POST /api/phan-anh` | `ma` |
| `POST /api/tro-ly/hoi` | `tra_loi` |

Ghi chú:

- **Bản tin cảnh báo.**
  - Bản tin thiếu trường cốt lõi bị bỏ, nhưng nếu nó có thể đang hiệu lực mà không còn bản nào khác đang hiệu lực thì app báo lỗi, không để màn hình trông như bình yên.
  - Thiếu `khu_vuc`: app ẩn khu vực và vẫn báo (hộp báo, màn khẩn) như bản tin toàn xã. Thà báo thừa còn hơn bỏ sót.
  - Thiếu `hieu_luc_tu`, `hieu_luc_den`: app ẩn giờ hiệu lực, không ghi "Không giới hạn". Giá trị `null` mới là không giới hạn.
  - Thiếu hoặc sai `loai`: bản tin vẫn hiện nhưng **không bật được màn khẩn**, vì không biết ghép với loại điểm nào. Cấp 3 thì vẫn bật hộp báo một lần ở thôn có bản tin; cấp 2 thì không.
- **Trang chủ.** Thiếu `tinh_hinh.cap.sat_lo` hoặc `tinh_hinh.cap.ngap` mà trường còn lại là 0 thì app không ghi "Bình thường".
- **Thời tiết.** Cần giờ và nhiệt độ hiện tại: lấy ở `hien_tai` (`t`, `nhiet_do`); không có thì lấy giờ cuối có `la_du_bao` = false trong `gio`. Không có ở cả hai chỗ thì báo lỗi. Tổng mưa chỉ hiện khi mọi giờ trong khoảng đều có `luong_mua`.
- **Điểm nguy cơ.** Thiếu `muc_do_nguy_co` thì điểm hiện "Chưa đánh giá" và không tạo vùng nguy hiểm, nên không có dải nhắc và màn khẩn quanh điểm sạt lở, lũ quét đó.
- **Geometry `null`** là hợp lệ (xóm chưa vẽ ranh giới).
- **Lớp dự báo.** `lop[].muc[].mau` chỉ cần khi `nhan` không thuộc bộ màu có sẵn của app.

## Cần máy chủ sửa

Phía app ghi lại, sau khi chạy bản thật trên máy ảo ngày 12/12/2026. Lúc 15:20 bản tin đang hiệu lực đã trả `khu_vuc` rỗng (toàn xã), nên chưa kiểm được tên khu vực sau khi sửa.

- **`khu_vuc` của `/canh-bao` (và `canh_bao` của `/trang-chu`) trả tên kèm toạ độ**, ví dụ `"Khu vực 4 (22.296, 106.146)"`. Cần trả đúng tên khu vực, không kèm toạ độ, và viết giống hệt `ten` của `/ban-do/thoi-tiet-diem`, vì app ghép bản tin với khu vực của người dùng theo tên này. Trong lúc chờ, app tự bỏ phần `(…)` ở cuối tên. Lúc 15:22, `/ban-do/thoi-tiet-diem` đã đổi sang tên thôn ("Thôn Bản Cằm"…), không còn "Khu vực 1–6": `khu_vuc` của bản tin cũng phải dùng đúng các tên này.
- **Một thôn chỉ có một tên, viết y hệt ở mọi nơi:** `thon` của `/danh-muc`, `ten` của `xom.geojson`, `ten` của điểm thời tiết (`/thoi-tiet`, `/ban-do/thoi-tiet-diem`) và `khu_vuc` của bản tin. Hiện (15:47 ngày 12/12/2026) danh mục và xom.geojson ghi "Bản Cằm", điểm thời tiết ghi "Thôn Bản Cằm". Trong lúc chờ, app so tên sau khi bỏ "(…)" ở cuối, bỏ tiền tố "Thôn "/"Xóm ", gộp khoảng trắng và không phân biệt hoa thường. Cách này không gỡ được các khác biệt khác như sai chính tả hay khác dấu.
- **Nên có id thôn dùng chung** cho cả bốn chỗ trên, để app so theo id thay vì theo tên. Hiện id không dùng chung được: xom.geojson có `id` 16–24, điểm của `/thoi-tiet` có `id` 15–23 (lệch nhau, ví dụ Bản Cằm là 19 ở xom.geojson và 18 ở `/thoi-tiet`), `/ban-do/thoi-tiet-diem` và `/danh-muc` không có id.
- **Thêm mức nguy cơ cho điểm ngập:** `muc_do_nguy_co` của `diem-ngap.geojson` đang null ở cả 33 điểm (14/12/2026). Cần ghi mức như điểm sạt lở (`thap`, `trung_binh`, `cao`, `rat_cao`). Khi có mức, app tự áp quy tắc Cao, Rất cao; trong lúc chờ, điểm ngập chỉ tính là điểm nguy hiểm khi thôn có bản tin ngập cấp 3.
- **Rà lại 6 điểm bị đánh dấu ngoài ranh giới xã** (`ngoai_ranh_gioi` = true): sạt lở #16, #123, #125, #126; ngập #138; khu sơ tán #181. Đối chiếu ngày 14/12/2026: #16 nằm trong ranh giới thôn Thống Nhất của `xom.geojson` nhưng vẫn bị đánh dấu ngoài xã, và 5 điểm còn lại cũng vậy. Cả 6 điểm nằm ngoài `ranh-gioi.geojson` cũ (110,911 km²) nhưng ở trong ranh giới mới (115,041 km²), cách mép 455–534 m. Có thể cờ này chưa được tính lại sau khi đổi ranh giới. App không dùng cờ này; chờ máy chủ tính lại theo ranh giới mới.
- **Ngược lại, 5 điểm không bị đánh dấu nhưng nằm ngoài ranh giới mới 16–70 m:** sạt lở #13, #29, #59, #103; ngập #134. Cần rà cùng lúc (có thể do sai số GPS).
- **Báo trước khi đổi dạng phản hồi.** Ngày 15/12/2026 `/thoi-tiet` bỏ `mua_24h_toi`, thêm `mua_hom_qua`, `mua_hom_nay`, `mua_hom_nay_da_do`, `mua_ngay_mai`. App bản trước vì vậy mất toàn bộ phần thời tiết. App đã tự cộng mưa 24 giờ tới từ `gio`, chưa dùng các trường mới và `nhac_mua` (đối tượng `{mm, label, tone, ngay}`). Khi app đã phát hành thì chỉ nên thêm trường, không bỏ hay đổi kiểu trường cũ.
- **Thêm trường `la_du_lieu_mau` (true hoặc false) cho mọi loại nội dung:** bản tin, tin, album, video, thôn (`xom.geojson`, điểm của `/thoi-tiet` và `/ban-do/thoi-tiet-diem`), cả trong danh sách và chi tiết. Hiện app bản thật phải đoán theo tên: bỏ mục có tên chứa "[MẪU]" hoặc "THỬ NGHIỆM" viết hoa. App đã đọc sẵn trường này: mục nào có thì app dùng nó thay cho so tên, không cần cập nhật app.
  - `thon` của `/danh-muc` là danh sách chuỗi nên không gắn trường được. Giữ nguyên kiểu chuỗi và không trả thôn mẫu ở đó.
- **Xoá dữ liệu thử trước khi phát hành app:**
  - 6 thôn "[MẪU] Xóm Mẫu…" trong `thon` của `/danh-muc` (thấy ngày 15/12/2026). Các thôn này hiện trong màn "Chọn thôn của bạn" và form phản ánh;
  - bản tin cảnh báo "THỬ NGHIỆM – không phải cảnh báo thật";
  - các tin có tiêu đề bắt đầu bằng "[MẪU]".

  Cũng còn bản tin cảnh báo "[MẪU]" (ví dụ "[MẪU] Cảnh báo sạt lở đất cấp 3 (đã hết hiệu lực)").
