# Hợp đồng API cho app PCTT Cường Lợi

> **Đã thay bằng `docs/api-may-chu.md`** (API thật của máy chủ). Chỗ khác nhau và cách app xử lý ở `docs/doi-chieu-api.md`. Tệp này chỉ giữ lại để tham khảo, không còn đúng với app.

Tài liệu này mô tả các API JSON mà app điện thoại cần, ở mục “Cần thêm” của `docs/dac-ta.md`. Phía máy chủ làm theo đúng tên trường ở đây. App hiện chạy bằng dữ liệu giả trong `assets/fixtures/`, cùng tên trường và cùng dạng dữ liệu với tài liệu này, nên khi máy chủ có API thì app chỉ việc đổi sang gọi thật.

Các API đã có (bản đồ, thời tiết) giữ nguyên, không nằm trong tài liệu này.

## Quy ước chung

- **Gốc địa chỉ:** `https://pcttcuongloi.girc.edu.vn`. Mọi đường dẫn bắt đầu bằng `/api`, không đòi CSRF token.
- **Định dạng:** JSON UTF-8. App gửi header `Accept: application/json`; lỗi cũng trả JSON, không trả trang HTML.
- **Tên trường:** chữ thường, nối bằng gạch dưới (`hieu_luc_tu`), giống các API đã có.
- **Thời gian:** chuỗi ISO 8601 có múi giờ, ví dụ `"2026-12-08T14:00:00+07:00"`.
- **Trường không có giá trị:** trả `null`, không bỏ trường. Danh sách rỗng trả `[]`.
- **Danh sách** bọc trong `{"data": [...]}`.
- **Trạng thái và nhãn “Mới”** do máy chủ tính. App không tự tính theo đồng hồ máy, vì máy rẻ hay sai giờ.
- **URL** ảnh và tệp là địa chỉ tuyệt đối. Ảnh thu nhỏ có cạnh dài khoảng 400px để tiết kiệm dung lượng 3G.
- **Giới hạn gọi:** như hiện tại, 120 lần mỗi phút cho mỗi IP. Quá giới hạn thì trả `429` kèm header `Retry-After` tính bằng giây. Khi tải dữ liệu nền, app đợi theo `Retry-After` rồi tự thử lại. Khi người dùng đang chờ (gửi phản ánh, tra mã), app báo lỗi ngay.
- **Bộ nhớ đệm:** nên gửi `Cache-Control: max-age` như các API đã có. App giữ tin và cảnh báo 2 phút.

### Mã lỗi dùng chung

| Mã | Khi nào | Thân phản hồi |
| --- | --- | --- |
| `200` | Thành công | Dữ liệu như từng mục dưới |
| `201` | Tạo phản ánh mới | `{"ma": "...", "created_at": "..."}` |
| `404` | Không có slug hoặc mã | `{"message": "Không tìm thấy."}` |
| `409` | Hai yêu cầu cùng `Idempotency-Key` đến cùng lúc | `{"message": "..."}`. App thử lại sau |
| `422` | Dữ liệu gửi lên không hợp lệ | Kiểu Laravel: `{"message": "...", "errors": {"truong": ["lý do"]}}` |
| `429` | Quá giới hạn gọi | Header `Retry-After` |
| `5xx` | Lỗi máy chủ | Bất kỳ. App coi như mất mạng: hiện dữ liệu đã lưu |

Câu trong `message` và `errors` được hiện thẳng cho người dân, nên viết tiếng Việt dễ hiểu.

### Mã trạng thái

| Trường | Giá trị |
| --- | --- |
| Bản tin cảnh báo `trang_thai` | `dang-hieu-luc` (Đang hiệu lực), `het-hieu-luc` (Hết hiệu lực), `da-thu-hoi` (Đã thu hồi) |
| Phản ánh `trang_thai` | `da-tiep-nhan` (Đã tiếp nhận, trên web đang ghi “Mới gửi”), `dang-xu-ly` (Đang xử lý), `da-xu-ly` (Đã xử lý), `khong-xu-ly` (Không xử lý) |
| `cap` | Số nguyên 0 đến 3: 0 Bình thường, 1 Cần chú ý, 2 Nguy cơ cao, 3 Rất cao |

## GET /api/danh-muc

Danh mục dùng chung: thôn, loại phản ánh, chuyên mục tin, số điện thoại. App giữ 1 ngày. Không có tham số.

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `xom` | mảng | có | Thôn, xóm, lấy từ bảng `xom` |
| `xom[].id` | số nguyên | có | Mã xóm, trùng `id` trong lớp bản đồ `xom` |
| `xom[].ten` | chuỗi | có | Tên xóm |
| `xom[].diem_thoi_tiet` | số nguyên, null | không | `id` điểm thời tiết (trong `/api/thoi-tiet`) dùng làm mặc định khi người dân chọn xóm này |
| `loai_phan_anh` | mảng | có | 7 loại sự việc của form phản ánh (`PhanAnh::LOAI`) |
| `loai_phan_anh[].khoa` | chuỗi | có | Khoá gửi lên ở trường `loai` của `POST /api/phan-anh` |
| `loai_phan_anh[].ten` | chuỗi | có | Tên hiển thị |
| `chuyen_muc` | mảng | có | Chuyên mục tin, đúng thứ tự hiện trên dải chip |
| `chuyen_muc[].khoa` | chuỗi | có | Giá trị tham số `chuyen-muc` của `/api/tin-tuc`. Cẩm nang là `huong-dan` |
| `chuyen_muc[].ten` | chuỗi | có | Tên hiển thị |
| `so_khan_cap` | mảng | có | Số khẩn cấp. App có sẵn 112 đến 115 để dùng khi chưa tải được |
| `so_khan_cap[].so` | chuỗi | có | Số điện thoại, chỉ gồm chữ số |
| `so_khan_cap[].ten` | chuỗi | có | Tên đơn vị |
| `so_truc_ban` | đối tượng, null | không | Số trực ban xã (`so`, `ten`). `null` thì app ẩn nút “Gọi trực ban xã” |

```json
{
  "xom": [
    {
      "id": 1,
      "ten": "Khu vực 1",
      "diem_thoi_tiet": 9
    },
    {
      "id": 2,
      "ten": "Khu vực 2",
      "diem_thoi_tiet": 10
    },
    {
      "id": 3,
      "ten": "Khu vực 3",
      "diem_thoi_tiet": 11
    },
    {
      "id": 4,
      "ten": "Khu vực 4",
      "diem_thoi_tiet": 12
    },
    {
      "id": 5,
      "ten": "Khu vực 5",
      "diem_thoi_tiet": 13
    },
    {
      "id": 6,
      "ten": "Khu vực 6",
      "diem_thoi_tiet": 14
    }
  ],
  "loai_phan_anh": [
    {
      "khoa": "sat-lo",
      "ten": "Sạt lở đất đá"
    },
    {
      "khoa": "lu-quet",
      "ten": "Lũ quét lũ ống"
    },
    {
      "khoa": "ngap-ung",
      "ten": "Ngập úng"
    },
    {
      "khoa": "duong-chia-cat",
      "ten": "Đường bị chia cắt"
    },
    {
      "khoa": "cay-do-dien-dut",
      "ten": "Cây đổ điện đứt"
    },
    {
      "khoa": "nha-hu-hai",
      "ten": "Nhà cửa hư hại"
    },
    {
      "khoa": "khac",
      "ten": "Khác"
    }
  ],
  "chuyen_muc": [
    {
      "khoa": "canh-bao",
      "ten": "Cảnh báo"
    },
    {
      "khoa": "du-bao",
      "ten": "Dự báo"
    },
    {
      "khoa": "chi-dao",
      "ten": "Chỉ đạo"
    },
    {
      "khoa": "bao-cao",
      "ten": "Báo cáo"
    },
    {
      "khoa": "hoat-dong",
      "ten": "Hoạt động"
    },
    {
      "khoa": "huong-dan",
      "ten": "Cẩm nang"
    }
  ],
  "so_khan_cap": [
    {
      "so": "112",
      "ten": "Cứu nạn cứu hộ"
    },
    {
      "so": "113",
      "ten": "Công an"
    },
    {
      "so": "114",
      "ten": "Cứu hoả"
    },
    {
      "so": "115",
      "ten": "Cấp cứu y tế"
    }
  ],
  "so_truc_ban": null
}
```

## GET /api/trang-chu

Dữ liệu Trang chủ. Tin mới lấy từ trang đầu của `/api/tin-tuc`, không nằm ở đây. App giữ 2 phút. Không có tham số.

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `canh_bao` | mảng | có | Bản tin đang hiệu lực (`BanTinCanhBao::active()`), mỗi phần tử giống một bản tin của `/api/canh-bao`. Rỗng thì app ẩn dải cảnh báo |
| `tinh_hinh` | đối tượng | có | Thẻ “Tình hình hôm nay” |
| `tinh_hinh.cap` | số nguyên | có | Cấp tô màu đầu thẻ, 0 đến 3 |
| `tinh_hinh.tieu_de` | chuỗi | có | Câu tình hình, ví dụ “Rét hại, giữ ấm cho người và gia súc” |
| `tinh_hinh.mua_lon_nhat_24h` | đối tượng | có | Mưa lớn nhất 24 giờ qua |
| `tinh_hinh.mua_lon_nhat_24h.gia_tri` | số | có | Lượng mưa, mm |
| `tinh_hinh.mua_lon_nhat_24h.khu_vuc` | chuỗi | có | Nơi đo, ví dụ “Khu vực 3” |
| `tinh_hinh.gio_giat_manh_nhat` | đối tượng | có | Gió giật mạnh nhất, cùng dạng: `gia_tri` (km/h) và `khu_vuc` |
| `tinh_hinh.so_diem_nguy_co` | số nguyên | có | Số điểm nguy cơ sạt lở và lũ quét |
| `tinh_hinh.cap_nhat_luc` | thời gian | có | Giờ cập nhật tình hình |
| `lien_ket_nhanh` | mảng | có | Liên kết nhanh (VRAIN, Windy…) |
| `lien_ket_nhanh[].ten` | chuỗi | có | Tên |
| `lien_ket_nhanh[].mo_ta` | chuỗi | có | Một dòng mô tả |
| `lien_ket_nhanh[].url` | chuỗi | có | Địa chỉ mở bằng trình duyệt |

Ví dụ (rút gọn `canh_bao` còn một bản tin):

```json
{
  "canh_bao": [
    {
      "id": 12,
      "loai": "Rét hại",
      "lop_du_bao": "ret",
      "cap": 2,
      "tieu_de": "Cảnh báo rét hại trên địa bàn xã Cường Lợi",
      "noi_dung": "Do ảnh hưởng của không khí lạnh tăng cường, từ chiều tối 08/12 xã Cường Lợi có rét hại.\nNhiệt độ trung bình ngày 6 đến 8°, thấp nhất 4 đến 5°. Đợt rét có thể kéo dài trên 10 ngày.",
      "khuyen_cao": "Giữ ấm cho người già, trẻ nhỏ và người ốm. Hạn chế ra ngoài lúc sáng sớm và ban đêm.\nKhông đốt than, củi để sưởi trong phòng kín.\nChe chắn chuồng trại, cho trâu bò ăn đủ. Không thả gia súc trên núi cao.\nTheo dõi bản tin trên app và loa truyền thanh của xã.",
      "khu_vuc": [
        {
          "id": 1,
          "ten": "Khu vực 1"
        },
        {
          "id": 2,
          "ten": "Khu vực 2"
        },
        {
          "id": 3,
          "ten": "Khu vực 3"
        },
        {
          "id": 4,
          "ten": "Khu vực 4"
        },
        {
          "id": 5,
          "ten": "Khu vực 5"
        },
        {
          "id": 6,
          "ten": "Khu vực 6"
        }
      ],
      "toan_xa": true,
      "hieu_luc_tu": "2026-12-08T18:00:00+07:00",
      "hieu_luc_den": "2026-12-18T18:00:00+07:00",
      "phat_luc": "2026-12-08T11:30:00+07:00",
      "thu_hoi_luc": null,
      "nguon": "UBND xã Cường Lợi",
      "trang_thai": "dang-hieu-luc"
    }
  ],
  "tinh_hinh": {
    "cap": 2,
    "tieu_de": "Rét hại, giữ ấm cho người và gia súc",
    "mua_lon_nhat_24h": {
      "gia_tri": 0.4,
      "khu_vuc": "Khu vực 3"
    },
    "gio_giat_manh_nhat": {
      "gia_tri": 32,
      "khu_vuc": "Khu vực 6"
    },
    "so_diem_nguy_co": 131,
    "cap_nhat_luc": "2026-12-08T15:00:00+07:00"
  },
  "lien_ket_nhanh": [
    {
      "ten": "VRAIN",
      "mo_ta": "Lượng mưa theo thời gian thực",
      "url": "https://vrain.vn"
    },
    {
      "ten": "Windy",
      "mo_ta": "Bản đồ gió và mưa dự báo",
      "url": "https://www.windy.com"
    },
    {
      "ten": "Khí tượng Thủy văn",
      "mo_ta": "Bản tin dự báo quốc gia",
      "url": "https://nchmf.gov.vn"
    }
  ]
}
```

## GET /api/canh-bao

Bản tin cảnh báo đã phát, mới nhất trước (theo `phat_luc`). Không trả bản nháp chờ duyệt. App giữ 2 phút. Bản đã lưu là bản tin app hiện khi mất mạng. Không có tham số. Đề xuất: nếu danh sách dài thì chỉ trả 50 bản tin gần nhất.

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `data` | mảng | có | Danh sách bản tin |
| `data[].id` | số nguyên | có | Mã bản tin |
| `data[].loai` | chuỗi | có | Loại thiên tai, ví dụ “Rét hại”, “Nguy cơ sạt lở đất” |
| `data[].lop_du_bao` | chuỗi, null | không | `khoa` của lớp dự báo tương ứng trong `/api/ban-do/du-bao` (`ret`, `sat_lo`, `lu`, `mua24`…). Nút “Xem trên bản đồ” bật lớp này |
| `data[].cap` | số nguyên | có | Cấp 0 đến 3 |
| `data[].tieu_de` | chuỗi | có | Tiêu đề |
| `data[].noi_dung` | chuỗi | có | Nội dung, chữ thường (không HTML). Đoạn cách nhau bằng `\n` |
| `data[].khuyen_cao` | chuỗi | có | Khuyến cáo, chữ thường. Mỗi việc cần làm một dòng, cách nhau bằng `\n`; app đánh số từng dòng |
| `data[].khu_vuc` | mảng | có | Xóm trong vùng cảnh báo |
| `data[].khu_vuc[].id` | số nguyên | có | `id` xóm, như trong `/api/danh-muc` |
| `data[].khu_vuc[].ten` | chuỗi | có | Tên xóm |
| `data[].toan_xa` | đúng/sai | có | `true` khi cảnh báo cả xã; app ghi “Toàn xã” thay cho danh sách xóm |
| `data[].hieu_luc_tu` | thời gian | có | Bắt đầu hiệu lực |
| `data[].hieu_luc_den` | thời gian | có | Hết hiệu lực |
| `data[].phat_luc` | thời gian | có | Giờ phát |
| `data[].thu_hoi_luc` | thời gian, null | không | Giờ thu hồi; `null` khi chưa thu hồi |
| `data[].nguon` | chuỗi | có | Cố định “UBND xã Cường Lợi” |
| `data[].trang_thai` | chuỗi | có | Xem mục Mã trạng thái. Máy chủ tính theo giờ máy chủ |

Ví dụ (một bản tin đang hiệu lực và một bản đã thu hồi):

```json
{
  "data": [
    {
      "id": 12,
      "loai": "Rét hại",
      "lop_du_bao": "ret",
      "cap": 2,
      "tieu_de": "Cảnh báo rét hại trên địa bàn xã Cường Lợi",
      "noi_dung": "Do ảnh hưởng của không khí lạnh tăng cường, từ chiều tối 08/12 xã Cường Lợi có rét hại.\nNhiệt độ trung bình ngày 6 đến 8°, thấp nhất 4 đến 5°. Đợt rét có thể kéo dài trên 10 ngày.",
      "khuyen_cao": "Giữ ấm cho người già, trẻ nhỏ và người ốm. Hạn chế ra ngoài lúc sáng sớm và ban đêm.\nKhông đốt than, củi để sưởi trong phòng kín.\nChe chắn chuồng trại, cho trâu bò ăn đủ. Không thả gia súc trên núi cao.\nTheo dõi bản tin trên app và loa truyền thanh của xã.",
      "khu_vuc": [
        {
          "id": 1,
          "ten": "Khu vực 1"
        },
        {
          "id": 2,
          "ten": "Khu vực 2"
        },
        {
          "id": 3,
          "ten": "Khu vực 3"
        },
        {
          "id": 4,
          "ten": "Khu vực 4"
        },
        {
          "id": 5,
          "ten": "Khu vực 5"
        },
        {
          "id": 6,
          "ten": "Khu vực 6"
        }
      ],
      "toan_xa": true,
      "hieu_luc_tu": "2026-12-08T18:00:00+07:00",
      "hieu_luc_den": "2026-12-18T18:00:00+07:00",
      "phat_luc": "2026-12-08T11:30:00+07:00",
      "thu_hoi_luc": null,
      "nguon": "UBND xã Cường Lợi",
      "trang_thai": "dang-hieu-luc"
    },
    {
      "id": 10,
      "loai": "Nguy cơ sạt lở đất",
      "lop_du_bao": "sat_lo",
      "cap": 2,
      "tieu_de": "Cảnh báo nguy cơ sạt lở đất tại Khu vực 2 và Khu vực 3",
      "noi_dung": "Mưa kéo dài nhiều ngày làm đất đá trên các taluy dọc đường liên xóm bị ngấm nước, có nguy cơ sạt lở.",
      "khuyen_cao": "Không ở trong nhà sát taluy khi trời mưa to.\nChuẩn bị sẵn đồ dùng thiết yếu để sơ tán khi có yêu cầu.\nKhông đi qua đoạn đường đã cắm biển cảnh báo.",
      "khu_vuc": [
        {
          "id": 2,
          "ten": "Khu vực 2"
        },
        {
          "id": 3,
          "ten": "Khu vực 3"
        }
      ],
      "toan_xa": false,
      "hieu_luc_tu": "2026-12-06T06:00:00+07:00",
      "hieu_luc_den": "2026-12-10T06:00:00+07:00",
      "phat_luc": "2026-12-06T05:45:00+07:00",
      "thu_hoi_luc": "2026-12-08T16:30:00+07:00",
      "nguon": "UBND xã Cường Lợi",
      "trang_thai": "da-thu-hoi"
    }
  ]
}
```

### Mã loại bản tin và loại điểm (cảnh báo vùng nguy hiểm, mục 19 của đặc tả)

**Chờ máy chủ xác nhận.** App dùng `lop_du_bao` để biết bản tin thuộc loại thiên tai nào. Bản tin gắn với địa điểm (bảng dưới) bật hộp báo trong app khi máy ở trong khu vực của bản tin (cấp 2 trở lên, mỗi bản tin một lần trên mỗi máy). Bản tin cấp 3 bật màn khẩn khi máy còn ở trong 300 m của điểm Cao, Rất cao cùng loại (một mã có thể ứng với nhiều loại điểm). Các mã khác (`ret`, `nang_nong`, `han_han`, `mua24`…) hoặc `null` chỉ hiện dải cảnh báo, không bật hộp báo hay màn khẩn.

| `lop_du_bao` | Thiên tai | Loại điểm cùng loại (lớp bản đồ) | Trạng thái |
| --- | --- | --- | --- |
| `sat_lo` | Sạt lở đất | Điểm sạt lở (`diem-sat-lo`) | **Chờ máy chủ xác nhận** |
| `lu` | Lũ, ngập | Điểm ngập (`diem-ngap`) | **Chờ máy chủ xác nhận** |
| `lu_quet` | Lũ quét, lũ ống | Điểm ngập (`diem-ngap`) và điểm sạt lở (`diem-sat-lo`) | **Chờ máy chủ xác nhận** mã này: `/api/ban-do/du-bao` chưa có lớp lũ quét. Nếu máy chủ dùng mã khác thì báo để app đổi |

Máy chủ thêm loại thiên tai gắn với địa điểm thì báo để app thêm vào bảng (`warningPointKinds` trong `lib/features/danger/domain/danger.dart`).

## GET /api/tin-tuc

Danh sách tin, mới nhất trước (theo `dang_luc`), mỗi trang 12 tin.

| Tham số | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `chuyen-muc` | chuỗi | không | `khoa` chuyên mục. Bỏ trống là mọi chuyên mục |
| `q` | chuỗi | không | Từ tìm trong tiêu đề, không phân biệt dấu và hoa thường |
| `trang` | số nguyên | không | Số trang, bắt đầu từ 1. Mặc định 1 |

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `data` | mảng | có | Tin của trang này |
| `data[].slug` | chuỗi | có | Dùng cho `/api/tin-tuc/{slug}` |
| `data[].tieu_de` | chuỗi | có | Tiêu đề |
| `data[].chuyen_muc` | đối tượng | có | `khoa` và `ten` của chuyên mục, như `/api/danh-muc` |
| `data[].anh_bia` | chuỗi, null | không | URL ảnh bìa cỡ thu nhỏ; `null` thì app hiện ô ảnh trống |
| `data[].dang_luc` | thời gian | có | Giờ đăng |
| `data[].luot_xem` | số nguyên | có | Lượt xem |
| `data[].moi` | đúng/sai | có | Hiện nhãn “Mới”. Đề xuất: đăng trong 48 giờ qua |
| `trang` | số nguyên | có | Trang hiện tại |
| `so_trang` | số nguyên | có | Tổng số trang, ít nhất 1. App tải tiếp khi `trang < so_trang` |
| `tong` | số nguyên | có | Tổng số tin khớp điều kiện |

Không có kết quả: `200` với `data` rỗng, `so_trang` 1, `tong` 0. Trang quá số trang: `data` rỗng.

```json
{
  "data": [
    {
      "slug": "ban-tin-du-bao-thoi-tiet-3-ngay-toi",
      "tieu_de": "Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi",
      "chuyen_muc": {
        "khoa": "du-bao",
        "ten": "Dự báo"
      },
      "anh_bia": null,
      "dang_luc": "2026-12-08T14:30:00+07:00",
      "luot_xem": 156,
      "moi": true
    }
  ],
  "trang": 1,
  "so_trang": 2,
  "tong": 14
}
```

## GET /api/tin-tuc/{slug}

Chi tiết một tin. Gồm mọi trường của một tin trong danh sách, thêm:

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `noi_dung_html` | chuỗi | có | Nội dung HTML đã lọc như trên web. Ảnh trong bài dùng URL tuyệt đối |
| `tep` | mảng | có | Tệp đính kèm, rỗng nếu không có |
| `tep[].ten` | chuỗi | có | Tên tệp hiển thị |
| `tep[].url` | chuỗi | có | Địa chỉ tải |
| `tep[].loai` | chuỗi | có | Đuôi tệp, chữ thường: `pdf`, `docx`… |
| `tep[].kich_thuoc` | số nguyên, null | không | Kích thước, byte |

Lỗi: `404` khi không có slug hoặc tin chưa xuất bản.

```json
{
  "slug": "ban-tin-du-bao-thoi-tiet-3-ngay-toi",
  "tieu_de": "Bản tin dự báo thời tiết 3 ngày tới cho xã Cường Lợi",
  "chuyen_muc": {
    "khoa": "du-bao",
    "ten": "Dự báo"
  },
  "anh_bia": null,
  "dang_luc": "2026-12-08T14:30:00+07:00",
  "luot_xem": 156,
  "moi": true,
  "noi_dung_html": "<p>Do ảnh hưởng của không khí lạnh tăng cường, từ chiều tối 08/12 xã Cường Lợi trời rét hại. Nhiệt độ thấp nhất 4 đến 6°, vùng núi cao có nơi dưới 4°.</p><p>Ngày 09/12: nhiều mây, có mưa nhỏ rải rác vào sáng sớm, lượng mưa dưới 1 mm. Gió Đông Bắc cấp 2 đến cấp 3. Nhiệt độ cao nhất 10 đến 11°.</p><p>Ngày 10/12: nhiều mây, không mưa. Rét hại tiếp diễn, nhiệt độ thấp nhất 5 đến 6°.</p><p>Ngày 11/12: trưa chiều hửng nắng, nhiệt độ cao nhất 12 đến 13°. Đêm và sáng sớm vẫn rét hại.</p>",
  "tep": [
    {
      "ten": "Ban-tin-du-bao-08-12.pdf",
      "url": "https://pcttcuongloi.girc.edu.vn/storage/tep/ban-tin-du-bao-08-12.pdf",
      "loai": "pdf",
      "kich_thuoc": 250880
    }
  ]
}
```

## GET /api/thu-vien-anh

Album đã xuất bản, mới nhất trước. App giữ 30 phút. Không có tham số.

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `data` | mảng | có | Danh sách album |
| `data[].slug` | chuỗi | có | Dùng cho `/api/thu-vien-anh/{slug}` |
| `data[].tieu_de` | chuỗi | có | Tên album |
| `data[].mo_ta` | chuỗi, null | không | Mô tả |
| `data[].ngay` | thời gian | có | Ngày của album |
| `data[].anh_bia` | chuỗi, null | không | URL ảnh bìa cỡ thu nhỏ |
| `data[].so_anh` | số nguyên | có | Số ảnh trong album |

```json
{
  "data": [
    {
      "slug": "dien-tap-ung-pho-sat-lo-khu-vuc-4",
      "tieu_de": "Diễn tập ứng phó sạt lở đất tại Khu vực 4 năm 2026",
      "mo_ta": null,
      "ngay": "2026-12-04T08:00:00+07:00",
      "anh_bia": "https://atm360253-s3user.vcos.cloudstorage.com.vn/thientai_cuongloi_thainguyen/public/khao-sat/sat-lo/nho/2026/11/efde2869-d165-4482-b0d4-dc69034a3060.jpg",
      "so_anh": 24
    }
  ]
}
```

## GET /api/thu-vien-anh/{slug}

Một album: mọi trường như trong danh sách, thêm danh sách ảnh. Lỗi `404` khi không có slug.

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `anh` | mảng | có | Ảnh trong album, theo thứ tự hiển thị |
| `anh[].u` | chuỗi | có | URL bản gốc, dùng khi xem toàn màn hình |
| `anh[].t` | chuỗi | có | URL bản thu nhỏ, dùng trong lưới |

`u` và `t` cùng cách đặt tên với ảnh điểm trong lớp bản đồ.

Ví dụ (rút gọn `anh` còn 2 ảnh):

```json
{
  "slug": "dien-tap-ung-pho-sat-lo-khu-vuc-4",
  "tieu_de": "Diễn tập ứng phó sạt lở đất tại Khu vực 4 năm 2026",
  "mo_ta": null,
  "ngay": "2026-12-04T08:00:00+07:00",
  "anh_bia": "https://atm360253-s3user.vcos.cloudstorage.com.vn/thientai_cuongloi_thainguyen/public/khao-sat/sat-lo/nho/2026/11/efde2869-d165-4482-b0d4-dc69034a3060.jpg",
  "so_anh": 24,
  "anh": [
    {
      "u": "https://atm360253-s3user.vcos.cloudstorage.com.vn/thientai_cuongloi_thainguyen/public/khao-sat/sat-lo/2026/11/d14a2137-f807-4720-a935-665dfc5c462f.jpg",
      "t": "https://atm360253-s3user.vcos.cloudstorage.com.vn/thientai_cuongloi_thainguyen/public/khao-sat/sat-lo/nho/2026/11/efde2869-d165-4482-b0d4-dc69034a3060.jpg"
    },
    {
      "u": "https://atm360253-s3user.vcos.cloudstorage.com.vn/thientai_cuongloi_thainguyen/public/khao-sat/sat-lo/2026/11/51a75ea5-b3c6-49db-94c4-7a98bf77684a.jpg",
      "t": "https://atm360253-s3user.vcos.cloudstorage.com.vn/thientai_cuongloi_thainguyen/public/khao-sat/sat-lo/nho/2026/11/1d3bbb92-f9a7-45c0-bd6a-15abf7784a1e.jpg"
    }
  ]
}
```

## GET /api/video

Video đã xuất bản, mới nhất trước. App giữ 30 phút. Không có tham số.

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `data` | mảng | có | Danh sách video |
| `data[].tieu_de` | chuỗi | có | Tiêu đề |
| `data[].mo_ta` | chuỗi, null | không | Mô tả |
| `data[].ngay` | thời gian | có | Ngày đăng |
| `data[].youtube_id` | chuỗi | có | Mã video YouTube, 11 ký tự. App lấy ảnh bìa từ YouTube |

```json
{
  "data": [
    {
      "tieu_de": "Phòng chống rét cho trâu bò",
      "mo_ta": null,
      "ngay": "2026-12-06T08:00:00+07:00",
      "youtube_id": "pcttVideo04"
    },
    {
      "tieu_de": "Diễn tập ứng phó sạt lở đất tại Khu vực 4",
      "mo_ta": null,
      "ngay": "2026-12-04T17:00:00+07:00",
      "youtube_id": "pcttVideo02"
    }
  ]
}
```

## GET /api/phan-anh/{ma}

Tra trạng thái một phản ánh, giống trang tra cứu trên web. Không trả ảnh, nội dung, họ tên và số điện thoại. Giữ giới hạn 30 lần mỗi phút cho mỗi IP. `ma` không phân biệt hoa thường (app gửi chữ hoa).

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `ma` | chuỗi | có | Mã phản ánh, 8 ký tự |
| `loai` | đối tượng | có | `khoa` và `ten` của loại sự việc, như `/api/danh-muc` |
| `trang_thai` | chuỗi | có | Xem mục Mã trạng thái |
| `created_at` | thời gian | có | Giờ gửi; mốc “Đã tiếp nhận” |
| `xu_ly_luc` | thời gian, null | không | Giờ cập nhật cuối; mốc của trạng thái hiện tại. `null` khi chưa xử lý |
| `tra_loi` | chuỗi, null | không | Trả lời của xã, chữ thường |
| `vi_tri_mo_ta` | chuỗi, null | không | Mô tả địa điểm người dân đã nhập |

Lỗi: `404` khi không có mã; `429` khi quá giới hạn (app báo ngay cho người dùng).

```json
{
  "ma": "K7P2QX9M",
  "loai": {
    "khoa": "cay-do-dien-dut",
    "ten": "Cây đổ điện đứt"
  },
  "trang_thai": "da-xu-ly",
  "created_at": "2026-12-05T09:12:00+07:00",
  "xu_ly_luc": "2026-12-07T16:40:00+07:00",
  "tra_loi": "Điện lực đã nối lại đường dây. Tổ công tác xã đã dọn cây đổ, đường liên xóm đi lại bình thường.",
  "vi_tri_mo_ta": "Khu vực 2 · đường liên xóm, gần cầu tràn"
}
```

## POST /api/phan-anh

Nhận form phản ánh (dùng lại `PublicReportController::store`), trả về mã. Thay cho dấu thời gian, ô bẫy và câu hỏi kiểm tra trên web, app sẽ gửi kèm mã xác thực thiết bị (Play Integrity trên Android, App Attest trên iOS); tên header và cách kiểm tra cần hai bên thống nhất. Giới hạn theo IP và bộ kiểm tra ảnh `SecureUploader` giữ nguyên.

**Header**

| Tham số | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `Idempotency-Key` | chuỗi | có | UUID phiên bản 4 do app tạo một lần cho mỗi phản ánh |
| `Accept` | chuỗi | có | `application/json` |

**Thân** (`multipart/form-data`). Tên trường là đề xuất; nếu form web đang dùng tên khác, máy chủ báo lại để app đổi theo.

| Tham số | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `loai` | chuỗi | có | `khoa` trong `loai_phan_anh` của `/api/danh-muc` |
| `mo_ta` | chuỗi | có | Mô tả sự việc, 10 đến 3000 ký tự |
| `xom_id` | số nguyên | không | `id` xóm người dân chọn |
| `lat` | số | không | Vĩ độ từ GPS. Có `lat` thì phải có `lon` |
| `lon` | số | không | Kinh độ từ GPS |
| `vi_tri_mo_ta` | chuỗi | khi không có `lat`, `lon` | Mô tả địa điểm |
| `ho_ten` | chuỗi | không | Họ tên người gửi |
| `so_dien_thoai` | chuỗi | không | Số điện thoại người gửi |
| `anh[]` | tệp | không | Tối đa 4 ảnh JPEG, mỗi ảnh tối đa 10 MB. App đã nén trước khi gửi |

**Trả về**

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `ma` | chuỗi | có | Mã phản ánh 8 ký tự (`PhanAnh::newCode()`) |
| `created_at` | thời gian | có | Giờ máy chủ nhận phản ánh, giống `created_at` của `GET /api/phan-anh/{ma}`. App lưu giờ này làm ngày gửi trong “Phản ánh của tôi”, không dùng giờ của máy (máy rẻ hay sai giờ) |

```json
{
  "ma": "K7P2QX9M",
  "created_at": "2026-12-05T09:12:00+07:00"
}
```

**Chống gửi trùng bằng `Idempotency-Key`.** Mạng 3G hay đứt đúng lúc chờ trả lời, nên app có thể gửi lại một phản ánh mà máy chủ đã nhận. App tạo khoá một lần, lưu cùng bản nháp và gửi y nguyên ở mọi lần thử, kể cả lần tự gửi từ hàng chờ khi có mạng lại.

- Lần đầu gặp khoá: tạo phản ánh, lưu khoá cùng phản ánh, trả `201` và `ma`.
- Gặp lại khoá cũ: **trả về mã và `created_at` của phản ánh đã tạo** với `200`, không tạo bản mới, không kiểm tra lại dữ liệu và ảnh.
- Hai yêu cầu cùng khoá đến cùng lúc: chỉ tạo một phản ánh (ràng buộc unique trên cột khoá). Yêu cầu còn lại trả `409`; app thử lại sau và nhận mã ở lần đó.
- Giữ khoá ít nhất 30 ngày.
- Thiếu khoá hoặc khoá sai dạng: `422`.

**Lỗi dữ liệu** trả `422` kiểu Laravel. Lỗi của từng ảnh dùng khoá có số thứ tự từ 0, để app chỉ ra ảnh nào bị từ chối:

```json
{
  "message": "Máy chủ không nhận ảnh thứ 2.",
  "errors": {
    "anh.1": ["Máy chủ không nhận ảnh thứ 2. Chọn ảnh khác rồi gửi lại."],
    "mo_ta": ["Mô tả cần ít nhất 10 ký tự."]
  }
}
```

## POST /api/hoi-dap/hoi

Bản sao của `POST /hoi-dap/hoi` trên web, đặt trong nhóm `/api` để bỏ CSRF. Giới hạn theo IP như web. Tên trường trả về là đề xuất; nếu web đang dùng tên khác, máy chủ báo lại để app đổi theo.

**Thân** (JSON)

| Tham số | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `cau_hoi` | chuỗi | có | Câu hỏi, tối đa 500 ký tự |
| `lich_su` | mảng | không | Tối đa 5 lượt gần nhất, cũ trước mới sau: `[{"hoi": "...", "dap": "..."}]` |

**Trả về**

| Trường | Kiểu | Bắt buộc | Ý nghĩa |
| --- | --- | --- | --- |
| `id` | số nguyên | có | Mã câu trả lời, dùng cho `POST /api/hoi-dap/danh-gia` |
| `tra_loi` | chuỗi | có | Câu trả lời, chữ thường (không HTML) |
| `nguon` | chuỗi, null | không | Nguồn của câu trả lời, ví dụ “Bản tin cảnh báo rét hại, phát 11:30 08/12” |
| `luc` | thời gian | có | Giờ máy chủ trả lời |

```json
{
  "id": 3021,
  "tra_loi": "Không nên. Đốt than, củi trong phòng kín sinh khí CO, có thể gây ngộ độc khi ngủ.",
  "nguon": "Cẩm nang “Phòng tránh ngộ độc khí than khi sưởi ấm”",
  "luc": "2026-12-08T16:54:00+07:00"
}
```

## POST /api/hoi-dap/danh-gia

Bản sao của `POST /hoi-dap/danh-gia`. Thân JSON: `id` (số nguyên, `id` của câu trả lời) và `danh_gia` (`1` là hữu ích, `-1` là chưa đúng). Trả `200` với `{"ok": true}`. App gửi một lần cho mỗi câu trả lời và không báo lỗi khi gửi hỏng.

## Ghi chú về API đã có

### Mức nguy cơ của điểm (`GET /api/ban-do/lop/{lop}.geojson`)

Trường `muc_do_nguy_co` trong `properties` của lớp `diem-sat-lo` và `diem-ngap`. Ngày 10/12/2026 máy chủ mới trả về `trung_binh`, `cao` và `null`.

| Mã | Nhãn trong app | Trạng thái |
| --- | --- | --- |
| `null` | Chưa đánh giá | Đã có trong dữ liệu |
| `thap` | Thấp | **Chờ máy chủ xác nhận** đúng mã này |
| `trung_binh` | Trung bình | Đã có trong dữ liệu |
| `cao` | Cao | Đã có trong dữ liệu |
| `rat_cao` | Rất cao | **Chờ máy chủ xác nhận** đúng mã này |

Gặp mã không có trong bảng, app hiện “Chưa đánh giá” và ghi vào nhật ký lỗi trên máy, kèm mã và `id` của điểm. Máy chủ thêm mức mới thì báo để app thêm vào bảng.

### Ranh giới thôn (`GET /api/ban-do/lop/xom.geojson`)

**Chờ máy chủ xác nhận.** Trường `id` trong `properties` của mỗi vùng phải trùng `id` của thôn trong `xom` của `GET /api/danh-muc`. Lần mở đầu, nút “Dùng vị trí của tôi” tìm vùng chứa vị trí máy rồi chọn thôn có cùng `id`; không trùng thì app coi như vị trí nằm ngoài xã.

Ngày 11/12/2026 lớp này mới có 4 vùng mẫu (tên bắt đầu bằng “[MẪU]”, `id` 1 đến 4), trong khi danh mục có 6 thôn. Máy chủ thay bằng ranh giới thật thì báo để app kiểm tra lại.

### Dự báo lưới (`GET /api/ban-do/du-bao`)

App đọc cùng các tệp với trang bản đồ của web, không cần endpoint mới:

| Tệp | App dùng | Lưu trên máy |
| --- | --- | --- |
| `/api/ban-do/du-bao` | `lop[]` (`khoa`, `nhan`, `ky`, `don_vi`, `thang`, `muc[]`), `thoi_diem.gio`/`ngay`/`tuan` (`t`, `v`, `max`), `luoi.phien_ban`, `bay_gio` | 10 phút |
| `/api/ban-do/du-bao/luoi.geojson?v={phien_ban}` | Toạ độ 4 góc của từng ô, theo thứ tự trong tệp | Bản gọn (khoảng 350 KB) theo `phien_ban` |
| `/api/ban-do/du-bao/{ky}/{ten}.json?v={v}` | Mảng `lop.{khoa}`: số nguyên = giá trị × `thang`, `null` là ô không tính | Không lưu, giữ 30 mốc gần nhất trong RAM |

Tên tệp giá trị theo cách của web: kỳ `gio` là giờ UTC `YYYYMMDDHH`, kỳ `ngay` và `tuan` là ngày ở Việt Nam `YYYYMMDD`. Mốc mặc định là mốc cuối không sau `bay_gio`. `luoi` là `null` thì app báo “Lớp dự báo đang được chuẩn bị”.

App dựa vào hai điều, **chờ máy chủ xác nhận**:

- Thứ tự phần tử trong mảng giá trị trùng thứ tự ô trong `luoi.geojson` cùng `phien_ban`. Độ dài lệch nhau thì app không tô lưới ở mốc đó.
- Tệp giá trị đã phát ra không đổi nội dung khi `v` giữ nguyên.

**Câu hỏi:** chip “Lũ quét lũ ống” trong đặc tả chưa có lớp nào trong `lop[]` (web chỉ có lớp điểm `diem-lu-quet`, đang trống). App hiện chip nhưng báo “Chưa có lớp dự báo lũ quét, lũ ống.” Máy chủ thêm lớp thì báo `khoa` để app nối vào chip.

## Chưa cần ở bản đầu

- `POST /api/thiet-bi` (đăng ký mã thông báo đẩy): bản đầu chưa có thông báo đẩy. Hợp đồng sẽ bổ sung khi làm phần này.
