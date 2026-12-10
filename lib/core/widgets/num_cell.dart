import 'package:material_ui/material_ui.dart';

/// Ô rộng cố định, căn giữa, cho số cần thẳng cột (giờ, nhiệt độ, số đếm):
/// Be Vietnam Pro không có chữ số đều cột.
class NumCell extends StatelessWidget {
  const NumCell(this.text, {super.key, required this.width, this.style});

  final String text;
  final double width;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: MediaQuery.textScalerOf(context).scale(width), // rộng theo cỡ chữ của máy

      child: Text(text, style: style, textAlign: TextAlign.center, maxLines: 1, softWrap: false),
    );
  }
}
