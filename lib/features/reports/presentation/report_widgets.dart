import 'dart:ui' show PathMetric;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_tag.dart';
import '../../../core/widgets/pressable.dart';
import '../data/report_photos.dart';
import '../domain/report.dart';

/// Nhãn trạng thái phản ánh (mục 10).
class ReportStatusTag extends StatelessWidget {
  const ReportStatusTag(this.status, {super.key});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      ReportStatus.received => (AppColors.cham50, AppColors.info),
      ReportStatus.processing => (CapLevel.c1.soft, CapLevel.c1.ink),
      ReportStatus.done => (CapLevel.c0.soft, CapLevel.c0.ink),
      ReportStatus.declined => (AppColors.base200, AppColors.muted),
    };
    return AppTag(status.label, background: bg, foreground: fg, large: true, strong: true);
  }
}

/// Ảnh của phản ánh lưu trên máy. Chưa đọc xong hoặc mất tệp thì hiện ô có icon ảnh.
class ReportPhoto extends ConsumerWidget {
  const ReportPhoto(this.name, {super.key, required this.size, this.error = false});

  final String name;
  final double size;

  /// Máy chủ không nhận ảnh này: viền đỏ.
  final bool error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const empty = Center(
      child: Icon(LucideIcons.image, size: AppSize.iconInBox, color: AppColors.muted),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.cham50,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: error ? AppColors.error : AppColors.line, width: error ? 2 : 1),
      ),
      child: Image.file(
        ref.watch(reportPhotosProvider).file(name),
        fit: BoxFit.cover,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(), // đỡ tốn RAM
        frameBuilder: (_, child, frame, sync) => frame == null && !sync ? empty : child,
        errorBuilder: (_, _, _) => empty,
      ),
    );
  }
}

/// Ô "Chụp ảnh", "Thư viện": viền nét đứt màu primary, icon trên, nhãn một dòng dưới.
/// Ô tối thiểu [size] × [size]; chữ to thì ô cao và rộng ra theo nhãn (nhãn phóng to như mọi chữ, không xuống dòng).
class AddPhotoTile extends StatelessWidget {
  const AddPhotoTile({super.key, required this.icon, required this.label, required this.size, this.onPressed});

  final IconData icon;
  final String label;
  final double size;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: label,
      builder: (context, pressed) => CustomPaint(
        foregroundPainter: const _DashedBorder(color: AppColors.primary),
        child: Container(
          constraints: BoxConstraints(minWidth: size, minHeight: size),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs / 2, vertical: AppSpace.gap),
          decoration: BoxDecoration(
            color: pressed ? AppColors.cham50 : AppColors.base100,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: AppSize.icon, color: AppColors.primary),
              const SizedBox(height: AppSpace.xs),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: AppText.tileLabel.copyWith(color: AppColors.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), const Radius.circular(AppRadius.control)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    for (final PathMetric m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += AppSize.dashOn + AppSize.dashOff) {
        canvas.drawPath(m.extractPath(d, d + AppSize.dashOn), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

/// Ô icon 96 nền nhạt ở đầu màn gửi xong / đã lưu.
class ResultIcon extends StatelessWidget {
  const ResultIcon({super.key, required this.icon, required this.background, required this.color});

  final IconData icon;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: AppSize.resultIcon,
    height: AppSize.resultIcon,
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppRadius.card)),
    child: Icon(icon, size: AppSize.resultIconGlyph, color: color),
  );
}

/// Nhóm trên form phản ánh: thẻ trắng, tiêu đề h3.
class FormGroup extends StatelessWidget {
  const FormGroup({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.card),
    decoration: BoxDecoration(
      color: AppColors.base100,
      border: Border.all(color: AppColors.line),
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(title, style: AppText.h3)),
        const SizedBox(height: AppSpace.cardGap),
        ...children,
      ],
    ),
  );
}

/// Dòng lỗi dưới một nhóm ô (chip loại sự việc, ảnh): 14 màu error kèm icon 16, trình đọc màn hình đọc ngay.
class FieldError extends StatelessWidget {
  const FieldError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(LucideIcons.triangleAlert, size: AppSize.chipIcon, color: AppColors.error),
          ),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: AppText.bodySm.copyWith(color: AppColors.error))),
        ],
      ),
    ),
  );
}

/// Ảnh đang được nén (ô giữ chỗ có vòng xoay nhỏ).
class PhotoBusyTile extends StatelessWidget {
  const PhotoBusyTile({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Đang nén ảnh',
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: AppColors.base200, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: const Center(
        child: SizedBox.square(
          dimension: AppSize.iconInButton,
          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
        ),
      ),
    ),
  );
}

/// Tên loại sự việc của phản ánh; chưa chọn thì "Phản ánh".
String reportTitle(ReportForm f) => f.type?.name ?? 'Phản ánh';
