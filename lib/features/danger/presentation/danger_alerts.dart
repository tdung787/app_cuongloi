import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/providers.dart';
import '../../../core/data/user_store.dart';
import '../../../core/platform/alarm.dart';
import '../../../core/theme/tokens.dart';
import '../../permissions/permission_page.dart' show rootNavigatorKey;
import '../../warnings/domain/warning.dart';
import '../data/danger_repository.dart';
import '../domain/danger.dart';

/// Đường dẫn màn khẩn (ngoài thanh tab).
const emergencyAlertPath = '/canh-bao-khan';

/// Báo khi trạng thái vùng nguy hiểm đổi; App gọi một lần. Chỉ chạy khi app đang mở (vị trí dừng theo dõi khi
/// app chạy nền), không gửi thông báo hệ thống. Màn khẩn: mỗi điểm tối đa một lần trong [Pending.dangerRepeat];
/// hộp báo cấp 2: mỗi bản tin một lần trên máy này.
void listenDangerAlerts(WidgetRef ref, GoRouter router) {
  ref.listenManual(dangerProvider, (_, next) => _alert(ref, router, next), fireImmediately: true);
}

Future<void> _alert(WidgetRef ref, GoRouter router, DangerState? danger) async {
  final store = ref.read(userStoreProvider);
  switch (danger?.alert) {
    case DangerAlert.emergency:
      final key = danger!.pointKey!;
      final limiter = await ref.read(alertLimiterProvider.future);
      if (!limiter.canAlert(key)) return;
      limiter.mark(key);
      store.write(UserKey.dangerAlerts, limiter.toJson()).ignore();
      router.push(emergencyAlertPath, extra: danger);
      return;
    case DangerAlert.warning:
      final warned = await ref.read(warnedWarningsProvider.future);
      if (!warned.add(danger!.warning!.id)) return;
      // Giữ 200 id gần nhất: id bản tin tăng dần, bản cũ đã hết hiệu lực.
      store.write(UserKey.warnedWarnings, (warned.toList()..sort()).reversed.take(200).toList()).ignore();
    case _:
      return;
  }
  final context = rootNavigatorKey.currentContext;
  if (context == null || !context.mounted) return;
  ref.read(alarmProvider).start(loop: false);
  final view = await showDialog<bool>(
    context: context,
    builder: (_) => WarningAlertDialog(warning: danger.warning!, nearbyOnly: danger.nearbyOnly),
  );
  if (view ?? false) router.go('/tin-tuc/canh-bao/${danger.warning!.id}');
}

/// Báo trong app khi máy ở khu vực có bản tin cấp 2 trở lên, hoặc gần điểm có bản tin cấp 2 (thay cho thông báo
/// đẩy của mục 19 ở bản đầu).
class WarningAlertDialog extends StatelessWidget {
  const WarningAlertDialog({super.key, required this.warning, this.nearbyOnly = false});

  final Warning warning;

  /// Máy không nằm trong thôn có bản tin, chỉ gần điểm của thôn đó ([DangerState.nearbyOnly]).
  final bool nearbyOnly;

  @override
  Widget build(BuildContext context) {
    final cap = warning.level;
    return AlertDialog(
      title: Text(nearbyOnly ? nearbyAlertTitle : 'Bạn đang ở trong vùng cảnh báo', style: AppText.h3),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.gap, vertical: AppSpace.xs),
            decoration: BoxDecoration(color: cap.solid, borderRadius: BorderRadius.circular(AppRadius.badge)),
            child: Text(cap.label, style: AppText.capBadge.copyWith(color: cap.onSolid)),
          ),
          const SizedBox(height: AppSpace.cardGap),
          Text(
            [warning.type, ?warning.areaText].join(' · '),
            style: AppText.body.copyWith(fontWeight: FontWeight.w600),
          ),
          if (validityText(warning) case final t?) Text(t, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Đóng')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xem bản tin')),
      ],
    );
  }
}
