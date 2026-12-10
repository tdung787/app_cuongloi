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

Future<void> showEmergencySheet(BuildContext context) => showAppSheet(
  context,
  title: 'Gọi khẩn cấp',
  subtitle: 'Chạm một dòng là gọi ngay.',
  builder: (_) => const EmergencyList(),
);

/// Mở trình gọi của máy với số đã điền sẵn. Android không cho app tự gọi số khẩn cấp,
/// nên đây là cách nhanh nhất: người dùng chỉ còn bấm nút gọi.
Future<bool> dialNumber(String number) => launchUrl(Uri(scheme: 'tel', path: number));

class EmergencyList extends StatelessWidget {
  const EmergencyList({super.key, this.dial = dialNumber});

  final Future<bool> Function(String number) dial;

  Future<void> _call(BuildContext context, String number) async {
    final ok = await dial(number).catchError((_) => false);
    if (!ok && context.mounted) {
      showAppSnackBar(context, 'Không mở được ứng dụng gọi điện. Hãy bấm số $number trên máy.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final e in emergencyNumbers) ...[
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
                  SizedBox(
                    width: 60,
                    child: Text(e.number, style: AppText.h2.copyWith(color: AppColors.error)),
                  ),
                  Expanded(child: Text(e.name, style: AppText.body)),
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
