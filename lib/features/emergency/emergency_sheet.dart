import 'dart:math';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/pressable.dart';

/// Số khẩn cấp để sẵn trong app, dùng được cả khi mất mạng.
// shortcut: chưa có số trực ban PCTT xã, Công an xã, Trạm y tế xã (câu hỏi mở); thêm khi xã cung cấp.
const emergencyNumbers = [
  (number: '112', name: 'Cứu nạn cứu hộ'),
  (number: '113', name: 'Công an'),
  (number: '114', name: 'Cứu hoả'),
  (number: '115', name: 'Cấp cứu y tế'),
];

/// Số ngắn như 112 nằm trong cột số bên trái.
const _shortNumber = 4;

/// Bề rộng tối thiểu của cột số (cỡ chữ 100%); chữ to thì cột nở theo số rộng nhất để số không xuống dòng.
const _numberColumn = 60.0;

Future<void> showEmergencySheet(BuildContext context) => showAppSheet(
  context,
  title: 'Gọi khẩn cấp',
  subtitle: 'Chạm một dòng để gọi.',
  builder: (_) => const EmergencyList(),
);

/// Mở trình gọi của máy với số đã điền sẵn. Android không cho app tự gọi số khẩn cấp,
/// nên đây là cách nhanh nhất: người dùng chỉ còn bấm nút gọi.
/// Bỏ dấu cách, chấm, gạch trong số hiển thị ("0208 3123 456").
Future<bool> dialNumber(String number) =>
    launchUrl(Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[^\d+*#]'), '')));

class EmergencyList extends StatelessWidget {
  const EmergencyList({super.key, this.numbers = emergencyNumbers, this.dial = dialNumber});

  final List<({String number, String name})> numbers;
  final Future<bool> Function(String number) dial;

  Future<void> _call(BuildContext context, String number) async {
    final ok = await dial(number).catchError((_) => false);
    if (!ok && context.mounted) {
      showAppSnackBar(context, 'Không mở được ứng dụng gọi điện. Hãy bấm số $number trên máy.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final numberStyle = AppText.h2.copyWith(color: AppColors.error);
    final scaler = MediaQuery.textScalerOf(context);
    var numberWidth = _numberColumn;
    for (final e in numbers.where((e) => e.number.length <= _shortNumber)) {
      final tp = TextPainter(
        text: TextSpan(text: e.number, style: numberStyle),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
      )..layout();
      numberWidth = max(numberWidth, tp.width + AppSpace.cardGap);
      tp.dispose();
    }
    return Column(
      children: [
        for (final e in numbers) ...[
          const Divider(),
          Pressable(
            onPressed: () => _call(context, e.number),
            semanticLabel: 'Gọi ${e.number}, ${e.name}',
            radius: 0,
            builder: (context, pressed) => Container(
              color: pressed ? AppColors.cham50 : null,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  if (e.number.length <= _shortNumber) ...[
                    SizedBox(
                      width: numberWidth,
                      child: Text(e.number, style: numberStyle, maxLines: 1, softWrap: false),
                    ),
                    Expanded(child: Text(e.name, style: AppText.body)),
                  ] else
                    // Số dài (số máy bàn, di động) không vừa cột 60: tên trên, số dưới.
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.name, style: AppText.body),
                          Text(e.number, style: numberStyle),
                        ],
                      ),
                    ),
                  const Icon(LucideIcons.phone, size: AppSize.icon, color: AppColors.error),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
