import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/app_switch_row.dart';
import '../../core/widgets/app_tab_bar.dart';
import '../../core/widgets/app_tag.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import '../emergency/emergency_sheet.dart';
import '../shell/app_shell.dart';

/// Trang ẩn "Thành phần" (nhấn giữ biểu tượng trên thanh tiêu đề, bản debug) để so với
/// docs/design/1-he-thong-thiet-ke. Trạng thái nhấn và focus xem bằng cách chạm hoặc dùng bàn phím.
class ThanhPhanPage extends StatefulWidget {
  const ThanhPhanPage({super.key});

  @override
  State<ThanhPhanPage> createState() => _ThanhPhanPageState();
}

class _ThanhPhanPageState extends State<ThanhPhanPage> {
  bool _sending = false;
  bool _warn = true;
  bool _news = false;
  int _chip = 0;
  final _desc = TextEditingController(
    text: 'Đất đá từ taluy dương sạt xuống đường liên xóm, lấp khoảng nửa mặt đường.',
  );

  final _hamlet = TextEditingController(text: 'Khu vực 2');
  final _phone = TextEditingController(text: '09123');

  @override
  void dispose() {
    _desc.dispose();
    _hamlet.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _send() {
    setState(() => _sending = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _sending = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    void noop() {}
    final tabs = [for (final t in appTabs) (label: t.label, icon: t.icon)];

    return Scaffold(
      appBar: AppBar(
        title: Text('Thành phần', style: AppText.h3.copyWith(color: AppColors.base100)),
        backgroundColor: AppColors.cham900,
        foregroundColor: AppColors.base100,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: [
          _Section('Màu', [
            _swatches(const {
              'cham-950': AppColors.cham950,
              'cham-900': AppColors.cham900,
              'cham-700': AppColors.cham700,
              'cham-100': AppColors.cham100,
              'cham-50': AppColors.cham50,
              'la-700': AppColors.la700,
              'la-50': AppColors.la50,
              'base-100': AppColors.base100,
              'base-200': AppColors.base200,
              'line': AppColors.line,
              'ink': AppColors.ink,
              'ink-2': AppColors.ink2,
              'muted': AppColors.muted,
              'error': AppColors.error,
              'success': AppColors.success,
            }),
            const SizedBox(height: 12),
            _swatches(const {
              'cham-500': AppColors.cham500,
              'cham-200': AppColors.cham200,
              'la-400': AppColors.la400,
              'la-300': AppColors.la300,
              'chart-rain': AppColors.chartRain,
              'chart-rain-peak': AppColors.chartRainPeak,
              'chart-temp': AppColors.chartTemp,
              'chart-cold': AppColors.chartCold,
              'info': AppColors.info,
              'map-water': AppColors.mapWater,
              'map-hamlet': AppColors.mapHamlet,
              'Ranh giới xã': AppColors.mapCommuneBorder,
              'Vị trí người dùng': AppColors.mapUser,
            }),
            const SizedBox(height: 12),
            for (final c in CapLevel.values)
              _swatches({'cap-${c.number}': c.solid, 'cap-${c.number}-soft': c.soft, 'cap-${c.number}-ink': c.ink}),
          ]),
          _Section('Thang chữ', [
            _type('display 32/37 700', 'Mưa kéo dài, đề phòng sạt lở', AppText.display),
            _type('h1 28/34 700', 'Tin và cảnh báo', AppText.h1),
            _type('h2 20/28 700', 'Gửi phản ánh', AppText.h2),
            _type('h3 18/26 600', 'UBND xã chỉ đạo rà soát hộ dân sống gần taluy', AppText.h3),
            _type('body-lg 18/29 400', 'Không ở lại trong nhà sát taluy, chân đồi khi trời mưa to.', AppText.bodyLg),
            _type('body 16/26 400', 'Chọn thôn để nhận cảnh báo đúng nơi bạn ở.', AppText.body),
            _type('body-sm 14/20 400', 'Cập nhật 14:45, 08/12 · Khu vực 2', AppText.bodySm),
            _type('caption 12/16 400', 'Nguồn: Open-Meteo', AppText.caption),
            _type('temp 48/48 600', '19°', AppText.temp),
          ]),
          _Section('Nút', [
            for (final v in AppButtonVariant.values.where((v) => v != AppButtonVariant.map)) ...[
              Wrap(
                spacing: AppSpace.gap,
                runSpacing: AppSpace.gap,
                children: [
                  AppButton(label: _sample(v), variant: v, onPressed: noop),
                  AppButton(
                    label: v == AppButtonVariant.danger ? 'Xoá' : _sample(v),
                    icon: v == AppButtonVariant.danger ? LucideIcons.trash2 : null,
                    variant: v,
                    onPressed: null,
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.gap),
            ],
            const SizedBox(height: AppSpace.gap),
            Wrap(
              spacing: AppSpace.gap,
              runSpacing: AppSpace.gap,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppButton(label: 'Gửi phản ánh', size: AppButtonSize.large, onPressed: noop),
                AppButton(label: 'Cho phép', onPressed: noop),
                AppButton(label: 'Gửi ngay', size: AppButtonSize.small, onPressed: noop),
              ],
            ),
            Wrap(
              spacing: AppSpace.gap,
              runSpacing: AppSpace.gap,
              children: [
                AppButton(label: 'Chỉ đường', icon: LucideIcons.navigation, onPressed: noop),
                AppButton(label: 'Gửi phản ánh', loading: _sending, onPressed: _send),
              ],
            ),
            Wrap(
              spacing: AppSpace.gap,
              runSpacing: AppSpace.gap,
              children: [
                AppButton(
                  icon: LucideIcons.layers,
                  semanticLabel: 'Lớp bản đồ',
                  variant: AppButtonVariant.map,
                  onPressed: noop,
                ),
                AppButton(
                  icon: LucideIcons.locateFixed,
                  semanticLabel: 'Vị trí của tôi',
                  variant: AppButtonVariant.map,
                  onPressed: noop,
                ),
              ],
            ),
          ]),
          _Section('Ô nhập', [
            const AppTextField(label: 'Họ tên', placeholder: 'Không bắt buộc', helper: 'Gợi ý 12 muted'),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Số điện thoại',
              controller: _phone,
              keyboardType: TextInputType.phone,
              error: 'Số điện thoại chưa đúng, ví dụ 0912345678.',
            ),
            const SizedBox(height: 12),
            AppTextField(label: 'Thôn, xóm', controller: _hamlet, enabled: false, suffixIcon: LucideIcons.chevronDown),
            const SizedBox(height: 12),
            AppTextField(label: 'Mô tả sự việc', controller: _desc, multiline: true, maxLength: 3000),
          ]),
          _Section('Chip', [
            Wrap(
              spacing: AppSpace.gap,
              runSpacing: AppSpace.gap,
              children: [
                for (final (i, l) in ['Tất cả', 'Cảnh báo', 'Dự báo'].indexed)
                  AppChip(label: l, selected: _chip == i, onPressed: () => setState(() => _chip = i)),
                AppChip(label: 'Sạt lở đất đá', icon: LucideIcons.check, selected: true, onPressed: noop),
              ],
            ),
            const SizedBox(height: AppSpace.gap),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.gap),
              decoration: BoxDecoration(
                color: AppColors.base200,
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: Wrap(
                spacing: AppSpace.gap,
                children: [
                  AppChip(label: 'Sạt lở', selected: true, floating: true, onPressed: noop),
                  AppChip(label: 'Lũ lụt', selected: false, floating: true, onPressed: noop),
                  AppChip(label: 'Rét', selected: false, floating: true, onPressed: noop),
                ],
              ),
            ),
          ]),
          _Section('Công tắc', [
            Wrap(
              spacing: 16,
              runSpacing: AppSpace.gap,
              children: [
                for (final (label, value, on) in [('Bật', true, true), ('Tắt', false, true), ('Vô hiệu', false, false)])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(value: value, onChanged: on ? (_) {} : null),
                      const SizedBox(width: 6),
                      Text(label),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.gap),
            AppSwitchRow(label: 'Cảnh báo cấp 2 và 3', value: _warn, onChanged: (v) => setState(() => _warn = v)),
            const Divider(),
            AppSwitchRow(label: 'Tin mới', value: _news, onChanged: (v) => setState(() => _news = v)),
          ]),
          _Section('Thẻ và đầu thẻ', [
            ..._stack(
              AppCard(
                child: Text(
                  'Nền trắng, viền line, bo 16, đệm 16. Không đổ bóng.',
                  style: AppText.bodySm.copyWith(color: AppColors.muted),
                ),
              ),
              AppCard(
                header: const CardHeader(icon: LucideIcons.cloudSun, title: 'Thời tiết'),
                child: Text(
                  'Đầu thẻ thường: vạch 3px, ô icon 32, tiêu đề 17/600.',
                  style: AppText.bodySm.copyWith(color: AppColors.muted),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.cardGap),
            ..._stack(
              AppCard(
                header: const CardHeader(icon: LucideIcons.triangleAlert, title: 'Tình hình hôm nay', cap: CapLevel.c2),
                child: Text(
                  'Truyền cấp 2: vạch và ô icon theo màu cấp.',
                  style: AppText.bodySm.copyWith(color: AppColors.muted),
                ),
              ),
              AppCard(
                header: const CardHeader(icon: LucideIcons.triangleAlert, title: 'Khuyến cáo', cap: CapLevel.c3),
                child: Text('Truyền cấp 3.', style: AppText.bodySm.copyWith(color: AppColors.muted)),
              ),
            ),
          ]),
          _Section('Trạng thái màn hình', [
            _caption('Đang tải: khung xương base-200'),
            AppCard(
              child: Row(
                children: [
                  const SkeletonBox(width: 72, height: 72),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        SkeletonBox(width: 60, height: 12),
                        SizedBox(height: 8),
                        SkeletonBox(height: 16),
                        SizedBox(height: 8),
                        SkeletonBox(width: 120, height: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _caption('Trống'),
            const EmptyState('Văn bản báo cáo sẽ được đăng tại đây.'),
            _caption('Lỗi mạng, có dữ liệu cũ'),
            OfflineBanner(dataTime: DateTime(2026, 12, 8, 13, 7)),
            _caption('Lỗi mạng, chưa có dữ liệu'),
            AppCard(child: ErrorRetry(onRetry: noop)),
          ]),
          _Section('Nhãn', [
            _caption('Nhãn cấp'),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final c in CapLevel.values) AppTag.cap(c)]),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final c in CapLevel.values) AppTag.cap(c, solid: true)]),
            _caption('Trạng thái phản ánh'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                const AppTag('Đã tiếp nhận', background: AppColors.cham50, foreground: AppColors.info, large: true),
                AppTag('Đang xử lý', background: CapLevel.c1.soft, foreground: CapLevel.c1.ink, large: true),
                AppTag('Đã xử lý', background: CapLevel.c0.soft, foreground: AppColors.success, large: true),
                const AppTag(
                  'Không xử lý',
                  background: AppColors.base200,
                  foreground: AppColors.muted,
                  border: true,
                  large: true,
                ),
              ],
            ),
            _caption('Nhãn phụ và nhãn Mới'),
            const Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                AppTag.sub('08/12'),
                AppTag.sub('Khu vực 2'),
                AppTag.sub('Dự báo'),
                AppTag.isNew(),
                AppTag('Đã lưu', background: AppColors.cham50, foreground: AppColors.primary),
              ],
            ),
          ]),
          _Section('Thanh tiêu đề, thanh tab', [
            _caption('Thường, cao 56'),
            AppHeader(onEmergency: () => showEmergencySheet(context)),
            _caption('Màn Bản đồ, cao 48 (chờ duyệt)'),
            AppHeader(compact: true, onSearch: noop, onEmergency: () => showEmergencySheet(context)),
            _caption('Cỡ chữ 200%'),
            MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
              child: AppHeader(onEmergency: () => showEmergencySheet(context)),
            ),
            _caption('Thanh tab, Trang chủ đang chọn'),
            _noInset(AppTabBar(tabs: tabs, currentIndex: 0, onTap: (_) {})),
            _caption('Tin đang chọn, có bản tin cấp 2 trở lên: chấm đỏ'),
            _noInset(AppTabBar(tabs: tabs, currentIndex: 3, dotIndex: 3, onTap: (_) {})),
          ]),
          _Section('Thông báo ngắn và bảng trượt đáy', [
            Wrap(
              spacing: AppSpace.gap,
              runSpacing: AppSpace.gap,
              children: [
                AppButton(
                  label: 'Hiện thông báo ngắn',
                  variant: AppButtonVariant.secondary,
                  onPressed: () => showAppSnackBar(context, 'Đã gửi phản ánh, mã K7P2QX9M', actionLabel: 'Xem'),
                ),
                AppButton(
                  label: 'Mở “Gọi khẩn cấp”',
                  variant: AppButtonVariant.danger,
                  onPressed: () => showEmergencySheet(context),
                ),
              ],
            ),
          ]),
        ],
      ),
    );
  }

  static String _sample(AppButtonVariant v) => switch (v) {
    AppButtonVariant.primary => 'Gửi phản ánh',
    AppButtonVariant.secondary => 'Dùng vị trí',
    AppButtonVariant.outline => 'Xem tất cả',
    AppButtonVariant.danger => 'Gọi khẩn cấp',
    AppButtonVariant.text || AppButtonVariant.map => 'Để sau',
  };

  static Widget _caption(String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(text, style: AppText.caption.copyWith(color: AppColors.muted)),
  );

  static List<Widget> _stack(Widget a, Widget b) => [a, const SizedBox(height: AppSpace.cardGap), b];

  static Widget _noInset(Widget child) => Builder(
    builder: (context) => MediaQuery.removePadding(context: context, removeBottom: true, child: child),
  );

  static Widget _type(String meta, String sample, TextStyle style) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(meta, style: AppText.caption.copyWith(color: AppColors.muted)),
        Text(sample, style: style),
      ],
    ),
  );

  static Widget _swatches(Map<String, Color> colors) => Wrap(
    spacing: AppSpace.gap,
    runSpacing: AppSpace.gap,
    children: [
      for (final MapEntry(key: name, value: color) in colors.entries)
        SizedBox(
          width: 100,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(color: AppColors.line),
                  borderRadius: BorderRadius.circular(AppRadius.badge),
                ),
              ),
              Text(name, style: AppText.tag),
              Text(
                '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
                style: AppText.caption.copyWith(color: AppColors.muted),
              ),
            ],
          ),
        ),
    ],
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: AppText.cardTitle)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
}
