import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/providers.dart';
import '../../../core/data/user_store.dart';
import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/pressable.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../emergency/emergency_sheet.dart';
import '../../permissions/permission_page.dart';
import 'hamlet_chooser.dart';

const _doneKey = 'da_mo_lan_dau';

/// Máy chưa qua lần mở đầu. Gán trong main (đọc từ máy trước khi dựng app); mặc định false cho test.
final firstRunProvider = Provider<bool>((ref) => false);

Future<bool> isFirstRun(UserStore store) async {
  final s = await store.read(UserKey.settings);
  return s is! Map || s[_doneKey] != true;
}

/// Lần mở đầu (mục 8). Bản đầu chưa có thông báo đẩy nên bỏ bước "Cho phép thông báo", còn 2 bước:
/// chọn thôn, cho phép vị trí. Bước nào cũng bỏ qua được; bước vị trí tự bỏ qua khi đã có quyền.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  static const _steps = 2;

  int _step = 0;
  bool _blocked = false; // vị trí đã bị từ chối hẳn: nút chính là "Mở cài đặt"

  LocationService get _location => ref.read(locationServiceProvider);

  Future<void> _toLocationStep() async {
    final access = await _location.access();
    if (!mounted) return;
    if (access == LocationAccess.granted) return _finish();
    setState(() {
      _step = 1;
      _blocked = access == LocationAccess.deniedForever;
    });
  }

  Future<void> _allowLocation() async {
    _blocked ? await _location.openSettings() : await _location.request();
    await _finish();
  }

  Future<void> _finish() async {
    final store = ref.read(userStoreProvider);
    final s = await store.read(UserKey.settings);
    await store.write(UserKey.settings, {if (s is Map) ...s, _doneKey: true});
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final bar = _StepBar(step: _step, steps: _steps, onSkip: _step == 0 ? _toLocationStep : _finish);
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = 0);
      },
      child: Scaffold(
        body: Column(
          children: [
            AppHeader(onEmergency: () => showEmergencySheet(context)),
            Expanded(
              child: _step == 0
                  ? HamletChooser(
                      top: bar,
                      actionLabel: 'Tiếp tục',
                      onDone: (h) async {
                        await saveHamlet(ref, h);
                        await _toLocationStep();
                      },
                    )
                  : Column(
                      children: [
                        bar,
                        Expanded(
                          child: PermissionExplainer(
                            permission: AppPermission.location,
                            blocked: _blocked,
                            onAllow: _allowLocation,
                            onLater: _finish,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Bước 1/2", vạch tiến độ, nút "Bỏ qua" (ảnh 21, 24).
class _StepBar extends StatelessWidget {
  const _StepBar({required this.step, required this.steps, required this.onSkip});

  final int step;
  final int steps;
  final VoidCallback onSkip;

  static const _segment = Size(52, 4); // đo trên ảnh 21

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: AppSpace.screen, top: AppSpace.xs),
    child: Row(
      children: [
        Semantics(
          label: 'Bước ${step + 1} trên $steps',
          excludeSemantics: true,
          child: Text('Bước ${step + 1}/$steps', style: AppText.bodySm.copyWith(fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: AppSpace.cardGap),
        // Chữ to thì vạch co lại, nhường chỗ cho chữ.
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: steps * (_segment.width + AppSpace.xs)),
              child: Row(
                children: [
                  for (var i = 0; i < steps; i++)
                    Expanded(
                      child: Container(
                        height: _segment.height,
                        margin: const EdgeInsets.only(right: AppSpace.xs),
                        decoration: BoxDecoration(
                          color: i <= step ? AppColors.primary : AppColors.line,
                          borderRadius: BorderRadius.circular(_segment.height),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Pressable(
          onPressed: onSkip,
          semanticLabel: 'Bỏ qua bước này',
          builder: (context, pressed) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen, vertical: AppSpace.xs),
            child: Text(
              'Bỏ qua',
              style: AppText.button.copyWith(color: pressed ? AppColors.cham900 : AppColors.primary),
            ),
          ),
        ),
      ],
    ),
  );
}
