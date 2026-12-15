// Token "Áo chàm", chép từ docs/dac-ta.md (mục Hệ thống thiết kế, Thành phần và trạng thái).
// Widget chỉ dùng giá trị ở đây, không viết mã màu, cỡ chữ, khoảng cách trực tiếp.
import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  // Màu chủ đạo
  static const cham950 = Color(0xFF161E3D);
  static const cham900 = Color(0xFF1F2A55);
  static const cham700 = Color(0xFF2A3A78);
  static const primary = cham700;
  static const cham100 = Color(0xFFE4E7F3);
  static const secondary = cham100;
  static const cham50 = Color(0xFFF1F3FA);
  static const la700 = Color(0xFF2D6A4F);
  static const la50 = Color(0xFFEEF8F0);
  static const base100 = Color(0xFFFFFFFF);
  static const base200 = Color(0xFFF3F4F1);
  static const line = Color(0xFFDCDFD8);
  static const ink = Color(0xFF1A1F2E);
  static const ink2 = Color(0xFF3A4152);
  static const muted = Color(0xFF5A6070);
  static const error = Color(0xFFB42318);
  static const success = Color(0xFF15803D);

  // Màu phụ và biểu đồ
  static const cham500 = Color(0xFF5566A8);
  static const cham200 = Color(0xFFC9D0EC);
  static const la400 = Color(0xFF74C69D);
  static const la300 = Color(0xFF95D5B2);
  static const chartRain = Color(0xFFA9B6E3);
  static const chartRainPeak = Color(0xFF2A3A78);
  static const chartTemp = Color(0xFFC2410C);
  static const chartCold = Color(0xFF6941C6);
  static const info = Color(0xFF2F5FB3);
  static const mapWater = Color(0xFF38BDF8);
  static const mapHamlet = Color(0xFF334155);
  static const mapCommuneBorder = Color(0xFFB91C1C);
  static const mapUser = Color(0xFF2563EB);

  /// Lớp phủ trên ảnh nền thời tiết: cham-950 độ đục 65%, chữ trắng đạt 4,5:1 kể cả trên ảnh trắng.
  static const photoScrim = Color(0xA6161E3D);

  /// Lớp mờ trên ảnh đang bị nhấn: cham-950 độ đục 15%.
  static const pressScrim = Color(0x26161E3D);

  /// Nền bản đồ thu nhỏ khi vẽ từ dữ liệu đã lưu.
  static const mapLand = Color(0xFFF2F1EC);

  /// Khu sơ tán trên bản đồ (ô xanh lá có icon lều).
  static const mapShelter = la700;

  /// Độ đục lớp lưới dự báo trên bản đồ nền (web: 0,6 đến 0,8). Đoán, không có trong đặc tả.
  static const mapGridOpacity = 0.7;

  /// Độ mờ nền vòng nguy hiểm 300 m quanh điểm (mục 19).
  static const mapDangerFill = 0.1;
}

/// Cấp cảnh báo thiên tai theo QĐ 18/2021/QĐ-TTg.
enum CapLevel {
  c0(0, 'Bình thường', Color(0xFF16A34A), Color(0xFFE7F5EC), Color(0xFF14532D)),
  c1(1, 'Theo dõi', Color(0xFFEAB308), Color(0xFFFEF6D3), Color(0xFF713F12)),
  c2(2, 'Nguy cơ cao', Color(0xFFF97316), Color(0xFFFFEAD8), Color(0xFF7C2D12)),
  c3(3, 'Rất cao', Color(0xFFDC2626), Color(0xFFFDE3E1), Color(0xFF7F1D1D));

  const CapLevel(this.number, this.name, this.solid, this.soft, this.ink);

  final int number;
  final String name;

  /// Màu đặc: chấm, vạch, nhãn đặc. Cấp 1 và 2 không dùng làm màu chữ.
  final Color solid;

  /// Nền nhạt: nền nhãn, nền dải cảnh báo.
  final Color soft;

  /// Chữ đặt trên nền nhạt.
  final Color ink;

  /// Chữ trên nền đặc: AppColors.ink ở cấp 0-2, trắng ở cấp 3 (đều đạt 4,5:1, xem test/contrast_test.dart).
  Color get onSolid => this == c3 ? AppColors.base100 : AppColors.ink;

  /// Luôn kèm chữ, không báo cấp chỉ bằng màu.
  String get label => 'Cấp $number - $name';
}

abstract final class AppText {
  static const family = 'BeVietnamPro';

  // Be Vietnam Pro không có chữ số đều cột (tnum): chỗ cần số thẳng cột thì đặt số
  // trong ô rộng cố định, căn giữa (xem NumCell).

  static TextStyle _s(double size, double line, FontWeight weight) => TextStyle(
    fontFamily: family,
    fontSize: size,
    height: line / size,
    fontWeight: weight,
    letterSpacing: 0, // chặn giãn chữ thừa hưởng từ bộ chữ mặc định Material 3
    color: AppColors.ink,
    leadingDistribution: TextLeadingDistribution.even,
  );

  // Thang chữ mobile
  static final display = _s(32, 37, FontWeight.w700);
  static final h1 = _s(28, 34, FontWeight.w700);
  static final h2 = _s(20, 28, FontWeight.w700);
  static final h3 = _s(18, 26, FontWeight.w600);
  static final bodyLg = _s(18, 29, FontWeight.w400);
  static final body = _s(16, 26, FontWeight.w400);
  static final bodySm = _s(14, 20, FontWeight.w400);
  static final caption = _s(12, 16, FontWeight.w400);
  static final temp = _s(48, 48, FontWeight.w600);

  // Chữ riêng của thành phần
  static final appName = _s(15, 20, FontWeight.w700);
  static final cardTitle = _s(17, 24, FontWeight.w600);
  static final button = _s(16, 24, FontWeight.w600);
  static final buttonSm = _s(14, 20, FontWeight.w600);
  static final chip = _s(14, 20, FontWeight.w500);
  static final fieldLabel = _s(14, 20, FontWeight.w500);
  static final badge = _s(14, 20, FontWeight.w500);
  static final capBadge = _s(14, 20, FontWeight.w600); // nhãn cấp: chữ đậm (ảnh 03, 07, 10)
  static final reportCode = _s(32, 40, FontWeight.w700).copyWith(letterSpacing: 2); // mã phản ánh, ảnh 15 và 18
  static final reportCodeMd = _s(28, 34, FontWeight.w700).copyWith(letterSpacing: 1); // mã ở đầu chi tiết phản ánh
  static final reportCodeSm = _s(18, 26, FontWeight.w700).copyWith(letterSpacing: 1); // mã trên thẻ "Đã gửi"
  static final tag = _s(12, 16, FontWeight.w500);
  static final tab = _s(12, 16, FontWeight.w500);
  static final tileLabel = _s(12, 16, FontWeight.w600); // nhãn ô "Chụp ảnh", "Thư viện"
}

abstract final class AppSpace {
  static const grid = 4.0;
  static const screen = 16.0; // lề màn hình
  static const card = 16.0; // đệm thẻ
  static const cardGap = 12.0; // khoảng giữa thẻ
  static const gap = 8.0; // khoảng giữa nút và chip
  static const xs = 4.0;
  static const section = 24.0; // giữa các mục của màn hình
}

abstract final class AppRadius {
  static const badge = 8.0; // nhãn, công tắc
  static const control = 10.0; // nút, ô nhập
  static const card = 16.0;
  static const sheet = 16.0; // bo trên bảng trượt
}

abstract final class AppSize {
  static const control = 44.0; // nút, ô nhập
  static const controlLg = 52.0;
  static const controlSm = 36.0;
  static const touch = 44.0; // vùng chạm tối thiểu
  static const icon = 20.0;
  static const iconInButton = 18.0;
  static const iconInBox = 24.0;
  static const iconBox = 32.0; // ô icon đầu thẻ, biểu tượng app trên thanh tiêu đề
  static const chip = 36.0;
  static const barTextScaleMax = 1.3; // cỡ chữ tối đa trên thanh tab và thanh nút đáy màn, khi người dùng phóng chữ
  static const chipIcon = 16.0;
  static const header = 56.0;
  static const tabBar = 64.0;
  static const tabBarContentMin = 52.0;

  /// Đệm dưới từ mức này trở lên coi là thanh 3 nút Android.
  static const threeButtonInset = 40.0;
  static const textAreaMin = 120.0;
  static const sheetHandle = Size(36, 4);
  static const cardBar = 3.0; // vạch màu trên đầu thẻ
  static const dot = 8.0;
  static const newsThumb = 96.0; // ảnh thẻ tin
  static const miniMap = 220.0; // bản đồ thu nhỏ trên Trang chủ
  static const warningBorder = 4.0; // viền trái thẻ và dải cấp của bản tin cảnh báo
  static const stepNumber = 24.0; // vòng số thứ tự bước khuyến cáo
  static const articleCover = 182.0; // ảnh đầu chi tiết tin
  static const skeletonTitle = 16.0; // vạch tiêu đề trong khung xương
  static const skeletonLine = 12.0; // vạch chữ trong khung xương
  static const mapPin = 24.0; // ghim khu sơ tán gần nhất
  static const mapPoint = 16.0; // đường kính chấm điểm nguy cơ (đặc tả: 16, viền trắng 2)
  static const mapDot = 2.5; // bán kính chấm nhà dân cư (lớp dan-cu) và lớp chấm của máy chủ
  static const mapPointOverview = 8.0; // chấm điểm khi xem cả xã trên bản đồ thu nhỏ
  static const mapPointRing = 2.0; // viền trắng ngoài chấm điểm
  static const mapPointHollow = 3.0; // viền màu của chấm rỗng (mức Thấp)
  static const mapUserDot = 6.0; // bán kính chấm vị trí của tôi
  static const mapUserHalo = 20.0; // bán kính quầng quanh vị trí của tôi
  static const mapUserRing = 5.0; // vòng màu cấp cách chấm vị trí, khi ở trong vùng nguy hiểm
  static const mapUserRingWidth = 3.0;
  static const mapFocusRadiusM = 1500.0; // bán kính tối thiểu (mét) khi phóng quanh vị trí
  static const chart = 160.0; // biểu đồ mưa và nhiệt độ
  static const hourCell = 60.0; // ô một giờ trong dải giờ
  static const tempCell = 32.0; // ô số nhiệt độ thẳng cột (Be Vietnam Pro không có chữ số đều cột)
  static const quickLink = 220.0; // thẻ liên kết nhanh
  static const weatherIcon = 32.0; // icon cạnh nhiệt độ lớn
  static const dayLabel = 84.0; // cột tên ngày "T4 09/12"
  static const rainCell = 60.0; // cột lượng mưa
  static const tempBar = 6.0; // độ dày thanh nhiệt độ
  static const tempBarMin = 24.0; // còn ít chỗ hơn thì hàng ngày tách hai dòng
  static const resultIcon = 96.0; // ô icon trên màn gửi xong, đã lưu, xin quyền
  static const resultIconGlyph = 32.0; // icon trong ô đó
  static const logo = 96.0; // logo xã trên màn Giới thiệu
  static const assistantMark = 64.0; // ô icon trợ lý AI đầu màn (ảnh 29)
  static const playButton = 56.0; // nút phát trên ảnh bìa video (ảnh 35)
  static const albumGap = 2.0; // khoảng giữa ảnh trong album (mục 14)
  static const timelineDot = 24.0; // vòng mốc thời gian của phản ánh
  static const timelineLine = 2.0; // đường nối các mốc
  static const timelineGap = 20.0; // khoảng giữa hai mốc liền nhau
  static const dashOn = 3.0; // nét đứt: đoạn vẽ
  static const dashOff = 3.0; // nét đứt: đoạn trống
  static const searchRow = 52.0; // dòng kết quả tìm kiếm trên bản đồ (mục 11)
  static const photoStrip = 88.0; // ảnh khảo sát trong băng ảnh của chi tiết điểm
  static const baseThumb = 64.0; // ô xem trước bản đồ nền trong bảng lớp
}

abstract final class AppShadow {
  // Giá trị bóng không có trong đặc tả, đoán theo ảnh.
  /// Vật nổi trên bản đồ (chip, nút nổi).
  static const soft = [BoxShadow(color: Color(0x1F161E3D), blurRadius: 6, offset: Offset(0, 2))];

  /// Bảng trượt từ dưới lên.
  static const sheetElevation = 16.0;
}

/// Các giá trị còn "Chờ duyệt" trong đặc tả. Duyệt xong chỉ cần đổi ở đây.
abstract final class Pending {
  /// Quyết định 2: màu mức nguy cơ của điểm. `hollow` = chấm rỗng (ruột trắng, viền 3).
  static const pointRisk = <String, ({Color color, bool hollow})>{
    'Chưa đánh giá': (color: Color(0xFF64748B), hollow: false),
    'Thấp': (color: Color(0xFFEAB308), hollow: true),
    'Trung bình': (color: Color(0xFFEAB308), hollow: false),
    'Cao': (color: Color(0xFFF97316), hollow: false),
    'Rất cao': (color: Color(0xFFDC2626), hollow: false),
  };

  /// Quyết định 2: nhãn "Mức nguy cơ: …" trên chi tiết điểm dùng nền nhạt và chữ của cấp cảnh báo cùng màu
  /// (cùng chữ thì cùng màu). Null: nền xám trung tính.
  static const pointRiskCap = <String, CapLevel?>{
    'Chưa đánh giá': null,
    'Thấp': CapLevel.c1,
    'Trung bình': CapLevel.c1,
    'Cao': CapLevel.c2,
    'Rất cao': CapLevel.c3,
  };

  /// Màu mức của lớp dự báo lưới: [gridLevelExtra] trước, rồi màu của mức cùng tên ở [pointRisk] (Trung bình, Cao,
  /// Rất cao); còn lại (mức mưa, nhiệt độ…) dùng màu máy chủ.
  static Color? gridLevel(String label) => gridLevelExtra[label] ?? pointRisk[label]?.color;

  /// Mức lưới không vẽ được như thang điểm. "Rất thấp" không có ở thang điểm: xanh rất nhạt của web.
  /// "Thấp" ở thang điểm là chấm rỗng viền #EAB308, ô lưới không vẽ rỗng được (gạch chéo thì nhoè ở ô nhỏ, độ đục 0,7)
  /// nên dùng vàng nhạt để khác "Trung bình" #EAB308.
  static const gridLevelExtra = <String, Color>{'Rất thấp': Color(0xFFDCFCE7), 'Thấp': Color(0xFFFDE68A)};

  /// Hình ghim theo lớp điểm, như web (`style.shape` của config/map.php): sạt lở tròn, lũ quét tam giác, ngập hình
  /// thoi. Đặc tả cũ ghi điểm ngập hình tam giác "giống web"; web đã đổi tam giác cho lũ quét.
  static const pointShapes = {'diem-sat-lo': 'circle', 'diem-lu-quet': 'triangle', 'diem-ngap': 'diamond'};

  /// Điểm ngập vẽ một màu như web (`style.color` của diem-ngap): máy chủ không có mức nguy cơ cho điểm ngập
  /// (12/12/2026: 33/33 điểm `muc_do_nguy_co` null).
  static const floodPointColor = Color(0xFF0284C7);

  // Quyết định 7: cảnh báo vùng nguy hiểm khi app đang mở (đặc tả mục 19).
  /// Bán kính vùng nguy hiểm quanh điểm có mức trong [dangerLevels], mét.
  static const dangerRadius = 300.0;

  /// Bán kính quanh điểm ngập chưa có mức, mét; chỉ tính khi thôn của máy hoặc thôn của điểm có bản tin ngập cấp 3.
  static const floodDangerRadius = 200.0;

  /// Mức phóng từ đây trở lên thì bản đồ vẽ mọi vòng nguy hiểm.
  static const dangerZoneZoom = 15.0;

  /// Vòng của điểm cách vị trí người dùng không quá chừng này (mét) thì vẽ ở mọi mức phóng.
  static const dangerZoneNearUser = 1000.0;

  /// Mức nguy cơ của điểm được tính là vùng nguy hiểm (khoá của [pointRisk]).
  static const dangerLevels = {'Cao', 'Rất cao'};

  /// Mỗi điểm (hoặc bản tin) báo tối đa một lần trong khoảng này.
  static const dangerRepeat = Duration(hours: 6);

  /// Âm báo và rung của màn khẩn lặp tới khi người dùng bấm một nút, tối đa chừng này.
  static const dangerAlarmMax = Duration(seconds: 60);

  // Quyết định 3: bố cục màn Bản đồ (đặc tả mục "Bố cục màn Bản đồ").
  /// Thanh tiêu đề trên màn Bản đồ: thu còn 48, bỏ dòng phụ, nút tìm kiếm lên thanh tiêu đề.
  static const mapHeader = 48.0;

  /// Dải chip thiên tai nổi trên bản đồ.
  static const mapChipRow = 48.0;

  /// Khoảng giữa các nút trong cột nút nổi bên phải (4 nút, mỗi nút 44).
  static const mapButtonGap = 8.0;

  /// Thanh thời gian: thu gọn 56; mở rộng = dòng đầu 44 + dòng ngày 32 + dòng giờ 44 + đệm 16.
  static const timelineCollapsed = 56.0;
  static const timelineRow = 44.0;
  static const timelineDayRow = 32.0;
  static const timelinePad = 16.0;
  static const timelineExpanded = timelineRow + timelineDayRow + timelineRow + timelinePad;

  /// Quyết định 6: biểu tượng app trên thanh tiêu đề. Người dùng đã chọn logo xã (cũng là biểu tượng app).
  static final Widget headerMark = Image.asset(
    communeLogoAsset,
    width: AppSize.iconBox,
    height: AppSize.iconBox,
    filterQuality: FilterQuality.medium,
  );

  /// Logo xã cỡ 96 trên màn Giới thiệu.
  static final Widget communeLogo = Image.asset(communeLogoAsset, width: AppSize.logo, height: AppSize.logo);

  /// Logo xã "Cường Lợi Ngày Mới", cắt tròn, nền trong suốt.
  static const communeLogoAsset = 'assets/images/logo_xa.png';

  /// Trang chính sách quyền riêng tư (bắt buộc khi lên Google Play và App Store). Đường dẫn đoán, chờ xã xác nhận.
  static final privacyPolicy = Uri.parse('https://pcttcuongloi.girc.edu.vn/chinh-sach-quyen-rieng-tu');
}
