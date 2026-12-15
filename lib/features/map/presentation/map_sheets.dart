import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../../core/widgets/pressable.dart';

/// Mở bảng trượt của màn Bản đồ trong khung của tab (thanh tab vẫn hiện, bảng che thanh thời gian).
/// [dim]: phủ mờ bản đồ (bảng lớp); chi tiết điểm và chú giải để bản đồ sáng như ảnh 03, 04.
Future<T?> showMapSheet<T>(BuildContext context, {required WidgetBuilder builder, bool dim = false}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      barrierColor: dim ? null : Colors.transparent,
      builder: builder,
    );

/// Dòng tiêu đề của bảng: chữ h2 và nút đóng 44.
class SheetHeader extends StatelessWidget {
  const SheetHeader(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(title, style: AppText.h2)),
              if (subtitle != null) Text(subtitle!, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
            ],
          ),
        ),
      ),
      Pressable(
        onPressed: () => Navigator.of(context).pop(),
        semanticLabel: 'Đóng',
        builder: (context, pressed) => Container(
          width: AppSize.touch,
          height: AppSize.touch,
          decoration: BoxDecoration(
            color: pressed ? AppColors.cham50 : null,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: const Icon(LucideIcons.x, size: AppSize.iconInBox, color: AppColors.ink),
        ),
      ),
    ],
  );
}

/// Tiêu đề nhóm trong bảng (14, đậm vừa, màu ink-2).
class SheetGroupTitle extends StatelessWidget {
  const SheetGroupTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.cardGap, bottom: AppSpace.gap),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppText.fieldLabel.copyWith(color: AppColors.ink2, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// Thông tin một đối tượng của lớp máy chủ khai báo mà app chưa có màn riêng: tên, rồi từng thuộc tính theo nhãn
/// trong `fields` của `/api/ban-do/lop` (bỏ ô trống).
class FeatureSheet extends StatelessWidget {
  const FeatureSheet({super.key, required this.title, required this.layerLabel, required this.rows});

  final String title;
  final String layerLabel;
  final List<(String label, String value)> rows;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.62),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.screen, AppSpace.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title, subtitle: layerLabel),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.cardGap),
                child: Text('Chưa có thông tin chi tiết.', style: AppText.body.copyWith(color: AppColors.muted)),
              ),
            for (final (label, value) in rows) ...[
              const SizedBox(height: AppSpace.cardGap),
              Text(label, style: AppText.bodySm.copyWith(color: AppColors.muted)),
              Text(value, style: AppText.body),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Các dòng của [FeatureSheet] từ thuộc tính [props] và nhãn [fields]; bỏ ô trống, ô đã làm tên và cờ
/// `ngoai_ranh_gioi` (cờ của máy chủ chưa tin được, app không dùng).
List<(String, String)> featureRows(Map<String, Object?> props, Map<String, String> fields, {String? skip}) => [
  for (final MapEntry(key: k, value: label) in fields.entries)
    if (k != skip && k != 'ngoai_ranh_gioi' && (props[k] is num || props[k] is bool || textOf(props[k]) != null))
      (label, props[k] is bool ? (props[k]! as bool ? 'Có' : 'Không') : props[k].toString().trim()),
];
