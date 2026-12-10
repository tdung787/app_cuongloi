import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../utils/format.dart';

/// Tiêu đề mục h2, giờ cập nhật bên phải (xuống dòng khi chữ to).
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.updatedAt, this.style});

  final String title;
  final DateTime? updatedAt;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity, // Wrap tự co theo nội dung; giãn ra để giờ cập nhật dạt sang phải
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpace.gap,
        children: [
          Semantics(header: true, child: Text(title, style: style ?? AppText.h2)),
          if (updatedAt != null) UpdatedAt(updatedAt!),
        ],
      ),
    );
  }
}

/// "Cập nhật 14:45".
class UpdatedAt extends StatelessWidget {
  const UpdatedAt(this.time, {super.key, this.color = AppColors.muted});

  final DateTime time;
  final Color color;

  @override
  Widget build(BuildContext context) => Text('Cập nhật ${hhmm(time)}', style: AppText.caption.copyWith(color: color));
}
