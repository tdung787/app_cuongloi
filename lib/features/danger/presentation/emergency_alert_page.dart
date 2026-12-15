import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/alarm.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../emergency/emergency_sheet.dart' show dialNumber;
import '../../home/presentation/situation_card.dart' show openDirections;
import '../../map/data/shelter_repository.dart';
import '../../warnings/domain/warning.dart';
import '../domain/danger.dart';
import 'danger_strip.dart' show pointPhrase;

/// Màn khẩn toàn màn hình (mục 19): máy trong vùng của điểm có bản tin cấp 3 cùng loại thiên tai ([pointWarning]).
/// Nền cap-3, chữ trắng, không có thanh tiêu đề và thanh tab. Âm báo và rung lặp tới khi người dùng bấm một nút,
/// tối đa [Pending.dangerAlarmMax].
class EmergencyAlertPage extends ConsumerStatefulWidget {
  const EmergencyAlertPage({super.key, required this.danger, this.dial = dialNumber, this.directions = openDirections});

  /// Trạng thái lúc bật màn khẩn ([DangerAlert.emergency]: có điểm và bản tin).
  final DangerState danger;
  final Future<bool> Function(String number) dial;
  final Future<bool> Function(double lat, double lon) directions;

  @override
  ConsumerState<EmergencyAlertPage> createState() => _EmergencyAlertPageState();
}

class _EmergencyAlertPageState extends ConsumerState<EmergencyAlertPage> {
  late final Alarm _alarm = ref.read(alarmProvider);
  Timer? _limit;
  bool _sounding = true;

  @override
  void initState() {
    super.initState();
    _alarm.start(loop: true);
    _limit = Timer(Pending.dangerAlarmMax, () => setState(_silence));
  }

  void _silence() {
    if (!_sounding) return;
    _sounding = false;
    _limit?.cancel();
    _alarm.stop();
  }

  @override
  void dispose() {
    _silence();
    super.dispose();
  }

  /// Bấm nút nào cũng tắt âm báo trước.
  void _press(void Function() action) {
    setState(_silence);
    action();
  }

  Future<void> _call() async {
    if (!await widget.dial('112') && mounted) showAppSnackBar(context, 'Không mở được trình gọi điện.');
  }

  Future<void> _toShelter() async {
    final nearest = await ref.read(nearestShelterProvider.future).catchError((_) => null);
    final ok = nearest != null && await widget.directions(nearest.shelter.lat, nearest.shelter.lon);
    if (!ok && mounted) {
      showAppSnackBar(
        context,
        nearest == null ? 'Chưa có danh sách khu sơ tán. Thử lại khi có mạng.' : 'Không mở được ứng dụng bản đồ.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const cap = CapLevel.c3;
    final fg = cap.onSolid;
    final w = widget.danger.warning!;
    final near = widget.danger.near!;
    final steps = w.adviceSteps.take(3).toList();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: cap.solid,
        // Nút ghim ở đáy, luôn thấy kể cả khi chữ to; phần chữ cuộn phía trên.
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    AppSpace.section,
                    AppSpace.screen,
                    AppSpace.screen,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Row(
                          children: [
                            Icon(LucideIcons.siren, size: AppSize.icon, color: fg),
                            const SizedBox(width: AppSpace.gap),
                            Flexible(
                              child: Text(cap.label, style: AppText.capBadge.copyWith(color: fg)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpace.gap),
                      if (widget.danger.nearbyOnly) ...[
                        Text(nearbyAlertTitle, style: AppText.h2.copyWith(color: fg)),
                        const SizedBox(height: AppSpace.gap),
                        Text([w.type, ?w.areaText].join(' · '), style: AppText.h3.copyWith(color: fg)),
                      ] else
                        Text(w.type, style: AppText.h1.copyWith(color: fg)),
                      const SizedBox(height: AppSpace.gap),
                      Text(
                        'Bạn đang cách ${pointPhrase(near.point)} khoảng ${fmtDistance(near.meters)}',
                        style: AppText.bodyLg.copyWith(color: fg, fontWeight: FontWeight.w600),
                      ),
                      if (validityText(w) case final t?) ...[
                        const SizedBox(height: AppSpace.xs),
                        Text(
                          'Hiệu lực: ${t.replaceRange(0, 1, t[0].toLowerCase())}',
                          style: AppText.body.copyWith(color: fg),
                        ),
                      ],
                      if (steps.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.section),
                        Text('Việc cần làm ngay', style: AppText.h3.copyWith(color: fg)),
                        const SizedBox(height: AppSpace.gap),
                        for (final (i, s) in steps.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpace.gap),
                            child: Text('${i + 1}. $s', style: AppText.body.copyWith(color: fg)),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.gap, AppSpace.screen, AppSpace.screen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Button(label: 'Gọi 112', icon: LucideIcons.phone, filled: true, onPressed: () => _press(_call)),
                    const SizedBox(height: AppSpace.cardGap),
                    _Button(
                      label: 'Chỉ đường tới khu sơ tán gần nhất',
                      icon: LucideIcons.navigation,
                      onPressed: () => _press(_toShelter),
                    ),
                    const SizedBox(height: AppSpace.cardGap),
                    _Button(
                      label: _sounding ? 'Tắt âm báo' : 'Đã tắt âm báo',
                      icon: _sounding ? LucideIcons.volumeX : LucideIcons.volumeOff,
                      onPressed: _sounding ? () => _press(() {}) : null,
                    ),
                    const SizedBox(height: AppSpace.cardGap),
                    _Button(
                      label: 'Tôi đã an toàn',
                      icon: LucideIcons.shieldCheck,
                      onPressed: () => _press(() => Navigator.of(context).maybePop()),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút trên nền cap-3: [filled] nền trắng chữ cap-3-ink (nút "Gọi 112"), còn lại viền trắng chữ trắng. Cao tối thiểu 52.
class _Button extends StatelessWidget {
  const _Button({required this.label, required this.icon, required this.onPressed, this.filled = false});

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    const cap = CapLevel.c3;
    final fg = filled ? cap.ink : cap.onSolid;
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Material(
        color: filled ? AppColors.base100 : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: filled ? BorderSide.none : BorderSide(color: cap.onSolid, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.controlLg),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen, vertical: AppSpace.gap),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: AppSize.iconInButton, color: fg),
                  const SizedBox(width: AppSpace.gap),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppText.button.copyWith(color: fg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
