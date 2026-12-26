# Hiển thị bản tin thời tiết mới trong app

Tài liệu giao việc cho người (hoặc trợ lý AI) sửa app. Đọc cùng `CLAUDE.md` của repo này. Viết ngày 26/12/2026.

## 1. Việc cần làm

Máy chủ có bản tin thời tiết mới: có ảnh bìa, bảng, nhãn màu theo mức, bản đồ theo thôn và biểu đồ. App đang chỉ đọc `doan_van` (văn bản thuần), nên bảng thành dòng có dấu `|`, mất nhãn màu, bản đồ và biểu đồ. Cần hiển thị `noi_dung_html`.

Việc này **thay thế quyết định ở mục 3.5 của `docs/doi-chieu-api.md`** ("Bỏ phần hiện HTML").

## 2. Máy chủ

- `GET /api/tin-tuc/{slug}` có thêm `noi_dung_html`. Trường `doan_van` và mọi trường cũ giữ nguyên.
- **Máy chủ thật chưa có trường này.** Nó nằm ở nhánh `ban-tin-moi` của repo web `pcttcuongloi`, chưa triển khai. Vì vậy app phải chạy đúng khi thiếu `noi_dung_html` (hiện `doan_van` như cũ). Chưa thử được với máy chủ thật, dùng mẫu ở mục 6.
- **Mọi bài** đều có `noi_dung_html`, không chỉ bản tin. Bài soạn trên web có thể có `h2`–`h4`, `ol`, `a`, `blockquote`, `figure`, `figcaption`, `hr`, `colspan`, `style="text-align: …"`. Bài cũ là các thẻ `p`.
- Không sửa máy chủ từ repo này.

Trả về (rút gọn):

```json
{
  "slug": "ban-tin-sang-cuong-loi-ngay-1212-hom-nay-co-nguy-co-sat-lo-dat-o-3-thon",
  "tieu_de": "Bản tin sáng Cường Lợi ngày 12/12: Hôm nay có nguy cơ sạt lở đất ở 3 thôn",
  "chuyen_muc": "thoi-tiet",
  "xuat_ban_luc": "2026-12-12T06:00:00+07:00",
  "anh": "https://…/storage/tin-tuc/2026/12/….jpg",
  "doan_van": ["Tổng quan", "Hiện tượng | Thời gian | Số thôn", "Nguy cơ sạt lở đất | hiện tại | Có nguy cơ: 3", "…"],
  "noi_dung_html": "<h2>Tổng quan</h2>…",
  "nguon": "…",
  "tep_dinh_kem": []
}
```

## 3. HTML của bản tin

- Thẻ: `h2`, `p`, `strong`, `em`, `ul`, `li`, `table/thead/tbody/tr/th/td`, `span`, `img`.
- Bảng: tối đa 3 cột ("Tổng quan" 3 cột, bảng lượng mưa 2 cột).
- Ảnh trong bài: bản đồ rộng 1000 px, biểu đồ rộng 1200 px, JPG. `alt` là mô tả tiếng Việt. Coi `src` có thể tương đối, ghép với `apiBase`.
- Ảnh bìa (`anh`): 1200×675 (16:9), **có chữ in trên ảnh**.
- Mục nào chưa có dữ liệu thì máy chủ ghi "Đang cập nhật". App hiện nguyên văn.
- Nhãn mức là `<span class="muc muc-…">`. App không nhận CSS của web, phải tự tô:

| Lớp | Nền | Chữ |
| --- | --- | --- |
| `muc-co-nguy-co`, `muc-cao` | `#FF8C00` | `#0F172A` |
| `muc-rat-cao` | `#CC0000` | trắng |
| `muc-mua-to` | `#4292C6` | `#0F172A` |
| `muc-mua-rat-to` | `#54278F` | trắng |
| `muc-ret-dam` | `#74A9CF` | `#0F172A` |
| `muc-ret-hai` | `#1E3A8A` | trắng |
| `muc-nang-nong` | `#FDBA74` | `#0F172A` |
| `muc-gay-gat` | `#EA580C` | `#0F172A` |
| `muc-dac-biet-gay-gat` | `#991B1B` | trắng |
| `muc-co-giong` | `#6D28D9` | trắng |

## 4. Sửa trong app

### 4.1. `pubspec.yaml`

```yaml
flutter_widget_from_html_core: ^0.18.0
```

Đã thử trên bản chép của app (Flutter 3.50.2): cài được, dựng đúng bảng, nhãn màu, danh sách ở khung 360, cỡ chữ 100% và 200%. Chưa thử ảnh tải từ mạng, chưa thử trên máy thật.

### 4.2. `lib/features/news/domain/news.dart`

Trong `NewsArticle`, thêm `final String? html;` với `html = textOf(j['noi_dung_html'])`. Giữ `doan_van` là trường cốt lõi.

### 4.3. `lib/features/news/presentation/article_page.dart`

Có `a.html` thì dùng `HtmlWidget`, không thì giữ vòng `for` đoạn văn hiện có:

```dart
if (a.html case final html?)
  HtmlWidget(
    html,
    baseUrl: Uri.parse(apiBase),
    textStyle: bodyStyle, // theo nút "Cỡ chữ" của bài
    customStylesBuilder: _htmlStyles,
    customWidgetBuilder: (e) => e.localName == 'img' && e.attributes['src'] != null
        ? _BodyImage(Uri.parse(apiBase).resolve(e.attributes['src']!), e.attributes['alt'] ?? 'Ảnh trong bài')
        : null,
    onTapUrl: (url) async {
      await _open(context, Uri.parse(apiBase).resolve(url));
      return true;
    },
  )
else
  // … các đoạn `doan_van` như cũ
```

`_htmlStyles` (kiểu bảng dưới đây đã thử; nhớ lấy màu từ token, không viết mã màu trong widget):

```dart
table: {'border-collapse': 'collapse', 'border-spacing': '0', 'width': '100%', 'font-size': '0.8em'}
th:    {'border': '1px solid <line>', 'padding': '6px', 'background-color': '<cham50>', 'text-align': 'left', 'vertical-align': 'top'}
td:    {'border': '1px solid <line>', 'padding': '6px', 'vertical-align': 'top'}
span.muc-*: {'background-color': '<nền>', 'color': '<chữ>', 'font-weight': 'bold'}
```

Đọc lớp bằng `e.classes`, tên thẻ bằng `e.localName`. Đổi `Color` sang chuỗi CSS:

```dart
String _css(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
```

Màu nhãn thêm vào `lib/core/theme/tokens.dart`, kiểm tương phản trong `test/contrast_test.dart`.

`_BodyImage` (viết mới):

- `Image.network` rộng hết khung, có `cacheWidth` như `_Cover` (máy 2 GB RAM).
- `semanticLabel` là `alt`. Lỗi hoặc mất mạng thì hiện chữ `alt`.
- Chạm để xem toàn màn hình, phóng to được: theo cách dùng `InteractiveViewer` ở `lib/features/media/presentation/album_page.dart`. Vùng chạm có nhãn cho TalkBack.

### 4.4. Ảnh bìa

`_Cover` đang cao cố định 182. Ở khung 360 gần đúng 16:9, máy rộng hơn sẽ cắt trên dưới và có thể mất chữ. Đề xuất đổi sang `AspectRatio(aspectRatio: 16 / 9)`. Việc này lệch đặc tả (`articleCover`) và làm đổi ảnh golden.

### 4.5. Tóm tắt

Dự báo thời tiết của ngày (trời, nhiệt độ, mưa, gió, độ ẩm) **chỉ nằm trong `tom_tat`**, không có trong `noi_dung_html` hay `doan_van`. Trang bài phải hiện `tom_tat` ngay trên nội dung (web để trong ô "Tóm tắt"), và nút "Nghe bài" đọc nó sau tiêu đề. Hiện `NewsItem` chưa đọc trường này: thêm `summary = textOf(j['tom_tat'])`. Bài không có thì ẩn ô.


### 4.6. Nghe bài

Vẫn đọc `doan_van`, thay dấu cột để giọng đọc không đọc ký hiệu:

```dart
_speaker.speak([a.info.title, ?a.info.summary, for (final p in a.paragraphs) p.replaceAll(' | ', ', ')]);
```

### 4.7. Dữ liệu giả và tài liệu

- Thêm `noi_dung_html` vào một bài trong `assets/fixtures/tin_tuc.json`, rồi chạy `dart run tool/gen_fixtures.dart`.
- `lib/core/network/fixture_json_api.dart`: thêm `'noi_dung_html'` vào danh sách `_without(…)` của danh sách tin.
- Đừng gắn HTML vào bài "Bản tin dự báo thời tiết 3 ngày tới" (test `news_test.dart` đang tìm đoạn văn thuần của bài này), hoặc sửa test dùng `findRichText: true`.
- Cập nhật `docs/doi-chieu-api.md` (dòng `/tin-tuc/{slug}` và mục 3.5) và `docs/api-may-chu.md` (mục `GET /tin-tuc/{slug}`).

## 5. Xong khi

- [ ] Bài có `noi_dung_html`: thấy bảng, nhãn màu, bản đồ, biểu đồ.
- [ ] Bài không có `noi_dung_html`: hiện như cũ.
- [ ] Khung 360×720, cỡ chữ 200%, nút "Cỡ chữ" của bài: không vỡ bố cục.
- [ ] Mất mạng: chữ vẫn đọc được từ bộ nhớ đệm, ảnh hiện chữ thay thế.
- [ ] `flutter analyze` sạch, có widget test cho bài có HTML, `flutter test` đạt.

Giao diện web để đối chiếu (trên máy phát triển, không nằm trong git): `../pcttcuongloi/anh-giao-dien/ban-tin-kieu-lao-cai/`.

## 6. Mẫu `noi_dung_html` (bản tin thử ngày mưa to)

Số liệu là dữ liệu dựng để thử. Đường dẫn ảnh trong mẫu không tải được.

```html
<h2>Tổng quan</h2>
<table><thead><tr><th>Hiện tượng</th> <th>Thời gian</th> <th>Số thôn</th></tr>
</thead><tbody><tr><td>Nguy cơ sạt lở đất</td> <td>hiện tại</td> <td><span class="muc muc-co-nguy-co">Có nguy cơ: 3</span></td></tr>
<tr><td>Nguy cơ lũ, lũ quét</td> <td>hiện tại</td> <td>Đang cập nhật</td></tr>
<tr><td>Mưa to</td> <td>24 giờ tới</td> <td><span class="muc muc-mua-rat-to">Mưa rất to: 2</span> · <span class="muc muc-mua-to">Mưa to: 4</span></td></tr>
<tr><td>Rét đậm, rét hại</td> <td>hôm nay</td> <td><span class="muc muc-ret-dam">Rét đậm: 5</span></td></tr>
<tr><td>Giông</td> <td>hôm nay</td> <td><span class="muc muc-co-giong">Có giông: 9</span></td></tr>
</tbody></table><h2>Thôn cần lưu ý</h2>
<p><strong>Cùng lúc nguy cơ sạt lở đất, mưa to và giông</strong> (2 thôn): Bản Cằm, Nà Chè.</p>
<p><strong>Cùng lúc nguy cơ sạt lở đất và giông</strong> (1 thôn): Bản Pìn.</p>
<p><strong>Cùng lúc mưa rất to và giông</strong> (2 thôn): Nà Nưa, Thống Nhất.</p>
<p><strong>Cùng lúc mưa to và giông</strong> (2 thôn): Văn Học, Nà Tâng.</p>
<p><strong>Nguy cơ sạt lở đất</strong> (3 thôn): Bản Pìn, Bản Cằm, Nà Chè.</p>
<p><strong>Mưa to 24 giờ tới</strong> (4 thôn): Nà Chè, Văn Học, Nà Tâng, Bản Cằm.</p>
<p><strong>Giông hôm nay</strong> (9 thôn): Hoa Lư, Vũ Loan, Bản Pìn, Bản Cằm, Nà Tâng, Văn Học, Nà Chè, Thống Nhất, Nà Nưa.</p>
<p><strong>Rét đậm hôm nay</strong> (5 thôn): Hoa Lư, Vũ Loan, Bản Cằm, Văn Học, Nà Nưa.</p>
<p><em>Rét đậm khi trung bình cả ngày từ 13 đến dưới 15 độ.</em></p>
<h2>Nguy cơ sạt lở đất</h2>
<p>Các thôn cần chú ý: Bản Pìn, Bản Cằm, Nà Chè.</p>
<p><img src="https://pcttcuongloi.girc.edu.vn/storage/tin-tuc/2026/12/24e776ca-ab32-42d6-b95e-63a46a73844d.jpg" alt="Bản đồ Nguy cơ sạt lở đất hiện tại" loading="lazy"></p>
<h2>Mưa to</h2>
<p>Trong 24 giờ tới, thôn Nà Nưa có lượng mưa dự báo cao nhất, 112,6 mm. Mưa rất to ở 2 thôn và mưa to ở 4 thôn.</p>
<p><img src="https://pcttcuongloi.girc.edu.vn/storage/tin-tuc/2026/12/0423b572-14ef-4e8c-9ceb-68f536e7d265.jpg" alt="Bản đồ Mưa to 24 giờ tới" loading="lazy"></p>
<table><thead><tr><th>Thôn</th> <th>Mưa dự báo 24 giờ tới</th></tr>
</thead><tbody><tr><td>Nà Nưa</td> <td>112,6 mm</td></tr>
<tr><td>Thống Nhất</td> <td>102,5 mm</td></tr>
<tr><td>Nà Chè</td> <td>87,9 mm</td></tr>
<tr><td>Văn Học</td> <td>77,5 mm</td></tr>
<tr><td>Nà Tâng</td> <td>64,9 mm</td></tr>
<tr><td>Bản Cằm</td> <td>52,4 mm</td></tr>
</tbody></table><h2>Rét đậm, rét hại</h2>
<p>Hôm nay, rét đậm ở các thôn như Hoa Lư, Vũ Loan và Bản Cằm.</p>
<p><img src="https://pcttcuongloi.girc.edu.vn/storage/tin-tuc/2026/12/2d2ea3a4-bb93-4b9e-a527-3f6d8e0159b8.jpg" alt="Bản đồ Rét đậm, rét hại hôm nay (12/12)" loading="lazy"></p>
<h2>Giông</h2>
<p>Hôm nay dự báo có giông ở: Hoa Lư, Vũ Loan, Bản Pìn, Bản Cằm, Nà Tâng, Văn Học, Nà Chè, Thống Nhất, Nà Nưa.</p>
<h2>Khuyến cáo</h2>
<ul><li><strong>Sạt lở đất:</strong> Các hộ ở gần taluy, sườn đồi, ven suối thường xuyên kiểm tra quanh nhà để phát hiện vết nứt trên đất, trên tường, cây nghiêng, nước suối đột ngột đục hoặc cạn. Khi có một trong các dấu hiệu này, đưa cả gia đình đến nơi an toàn ngay, báo trưởng xóm hoặc chính quyền xã, không quay lại lấy tài sản. Nhà sát chân taluy nên chủ động ngủ nhờ nơi khác trong những đêm mưa to.</li>
 <li><strong>Mưa to, lũ:</strong> Không đi qua ngầm tràn, suối, đoạn đường ngập khi nước đang dâng hoặc chảy xiết; không vớt củi, đánh bắt cá trên sông, suối lúc có lũ. Hạn chế đi lại gần taluy, sườn đồi khi mưa to. Chuẩn bị sẵn đèn pin, nước uống, thuốc, giấy tờ; đưa tài sản, vật nuôi lên cao và sơ tán ngay khi chính quyền yêu cầu.</li>
 <li><strong>Rét đậm, rét hại:</strong> Giữ ấm cho người già, trẻ nhỏ, người có bệnh nền; hạn chế ra ngoài lúc đêm khuya và sáng sớm. Tuyệt đối không đốt than, củi để sưởi trong phòng kín vì có thể gây ngạt khí dẫn đến tử vong. Che chắn chuồng trại, dự trữ rơm, cỏ, cho trâu bò ăn đủ, uống nước ấm; không thả rông, không bắt cày kéo trong những ngày rét hại.</li>
 <li><strong>Giông, sét:</strong> Khi có giông, không trú dưới gốc cây to, cột điện; rút phích cắm các đồ điện trong nhà.</li>
</ul><h2>Nhiệt độ và mưa</h2>
<p>Hôm nay, mưa được dự báo từ sáng đến tối, rộng nhất vào buổi sáng. Hôm nay, thôn Văn Học lạnh nhất, 12 độ lúc 4 giờ. Đến 12 giờ hôm nay, thôn Nà Chè ấm nhất, 17 độ.</p>
<p><img src="https://pcttcuongloi.girc.edu.vn/storage/tin-tuc/2026/12/58347d2a-e6dd-4be6-b36a-9fe2f474d031.jpg" alt="Biểu đồ Nhiệt độ hôm nay, từ thôn lạnh nhất đến thôn ấm nhất" loading="lazy"></p>
<p><img src="https://pcttcuongloi.girc.edu.vn/storage/tin-tuc/2026/12/c1162383-78a0-4cb9-851d-be27814bb962.jpg" alt="Biểu đồ số thôn có mưa theo buổi" loading="lazy"></p>
<p><em>Bản tin tổng hợp tự động lúc 06:00 12/12 từ số liệu dự báo và mô hình của Hệ thống thông tin thời tiết và cảnh báo thiên tai xã Cường Lợi, lời dẫn do trí tuệ nhân tạo viết từ số liệu này; không phải bản tin cảnh báo của cơ quan khí tượng thủy văn.</em></p>
```
