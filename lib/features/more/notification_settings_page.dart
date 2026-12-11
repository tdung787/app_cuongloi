import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/providers.dart';
import '../../core/data/user_store.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/app_switch_row.dart';
import '../../core/widgets/back_link.dart';
import 'more_page.dart';

/// Loại thông báo: khoá lưu, nhãn, giải thích, bật sẵn hay không (mục 15).
const notificationKinds = <({String key, String label, String description, bool on})>[
  (
    key: 'cap23',
    label: 'Cảnh báo cấp 2 và 3',
    description: 'Nguy cơ cao, rất cao. Ưu tiên cao, có âm thanh riêng.',
    on: true,
  ),
  (key: 'cap1', label: 'Cảnh báo cấp 1', description: 'Theo dõi. Ưu tiên thường.', on: true),
  (key: 'thu_hoi', label: 'Thu hồi bản tin', description: 'Khi xã thu hồi một bản tin đã phát.', on: true),
  (key: 'tra_loi', label: 'Trả lời phản ánh', description: 'Khi phản ánh của bạn đổi trạng thái.', on: true),
  (key: 'tin_moi', label: 'Tin mới', description: 'Tin đăng mới trong mọi chuyên mục.', on: false),
];

/// Lựa chọn thông báo, lưu trên máy (`settings.thong_bao`).
class NotificationPrefs extends AsyncNotifier<Map<String, bool>> {
  static const _key = 'thong_bao';

  UserStore get _store => ref.read(userStoreProvider);

  @override
  Future<Map<String, bool>> build() async {
    final s = await _store.read(UserKey.settings);
    final saved = s is Map && s[_key] is Map ? s[_key] as Map : const {};
    return {for (final k in notificationKinds) k.key: saved[k.key] is bool ? saved[k.key] as bool : k.on};
  }

  Future<void> set(String key, bool on) async {
    final next = {...?state.value, key: on};
    state = AsyncData(next);
    final s = await _store.read(UserKey.settings);
    await _store.write(UserKey.settings, {if (s is Map) ...s, _key: next});
  }
}

final notificationPrefsProvider = AsyncNotifierProvider<NotificationPrefs, Map<String, bool>>(NotificationPrefs.new);

/// Cài đặt thông báo (mục 15, ảnh 27). Bản đầu chưa có thông báo đẩy nên tab Thêm ẩn mục này
/// ([showNotificationSettings]); lựa chọn đã lưu sẽ gửi kèm khi đăng ký thông báo (`POST /api/thiet-bi`).
/// shortcut: chưa có dải "Thông báo đang bị tắt trong cài đặt máy" (ảnh 28): cần quyền thông báo, làm cùng thông báo đẩy.
class NotificationSettingsPage extends ConsumerWidget {
  const NotificationSettingsPage({super.key});

  Future<void> _toggle(BuildContext context, WidgetRef ref, String key, bool on) async {
    if (key == 'cap23' && !on) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text('Bạn sẽ không nhận cảnh báo nguy hiểm. Vẫn tắt?', style: AppText.body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Giữ bật')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Vẫn tắt')),
          ],
        ),
      );
      if (sure != true) return;
    }
    await ref.read(notificationPrefsProvider.notifier).set(key, on);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPrefsProvider).value;
    BoxDecoration card() => BoxDecoration(
      color: AppColors.base100,
      border: Border.all(color: AppColors.line),
      borderRadius: BorderRadius.circular(AppRadius.card),
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.section),
      children: [
        const BackLink(label: 'Thêm', fallback: '/them'),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.cardGap, AppSpace.screen, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text('Cài đặt thông báo', style: AppText.h1)),
              const SizedBox(height: AppSpace.card),
              Container(decoration: card(), child: const MyHamletRow()),
              const SizedBox(height: AppSpace.cardGap),
              if (prefs != null)
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: card(),
                  child: Column(
                    children: [
                      for (final (i, k) in notificationKinds.indexed) ...[
                        if (i > 0) const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.xs),
                          child: AppSwitchRow(
                            label: k.label,
                            description: k.description,
                            value: prefs[k.key]!,
                            onChanged: (on) => _toggle(context, ref, k.key, on),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
