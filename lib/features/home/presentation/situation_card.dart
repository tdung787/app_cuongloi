import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/app_tag.dart';
import '../../map/data/shelter_repository.dart';
import '../../map/domain/shelters.dart';
import '../domain/home_data.dart';

/// Thẻ "Tình hình hôm nay": đầu thẻ tô theo cấp, câu tình hình, 3 dòng số liệu, khu sơ tán gần nhất.
class SituationCard extends StatelessWidget {
  const SituationCard({super.key, required this.situation});

  final TodaySituation situation;

  String _peak(PeakValue p, String unit) => ['${fmtNum(p.value)} $unit', if (p.value != 0) ?p.place].join(' · ');

  @override
  Widget build(BuildContext context) {
    final s = situation;
    // Ô có giá trị null thì ẩn (máy chủ không có số liệu, hoặc không khu vực nào có cấp).
    final facts = [
      if (s.rain case final rain?)
        _Fact(icon: LucideIcons.cloudRain, label: 'Mưa lớn nhất 24 giờ (đã qua và dự báo)', value: _peak(rain, 'mm')),
      if (s.gust case final gust?)
        _Fact(icon: LucideIcons.wind, label: 'Gió giật mạnh nhất 24 giờ tới', value: _peak(gust, 'km/h')),
      if (s.riskPoints case final n?)
        _Fact(
          icon: LucideIcons.mountain,
          label: 'Điểm nguy cơ ở khu vực đang có cảnh báo',
          value: s.riskHamlets == null ? '$n điểm' : '$n điểm · ${s.riskHamlets} thôn',
        ),
    ];
    return AppCard(
      header: CardHeader(
        icon: LucideIcons.triangleAlert,
        title: 'Tình hình hôm nay',
        subtitle: s.updatedAt == null ? null : 'Cập nhật ${hhmm(s.updatedAt!)}',
        cap: s.level,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.level case final level?) ...[
            Align(alignment: Alignment.centerLeft, child: AppTag.cap(level)),
            const SizedBox(height: AppSpace.gap),
            Text(s.headline!, style: AppText.display),
            const SizedBox(height: AppSpace.cardGap),
          ],
          if (facts.isNotEmpty) ...[
            for (final (i, f) in facts.indexed) ...[if (i > 0) const Divider(height: 1), f],
            const SizedBox(height: AppSpace.cardGap),
          ],
          const ShelterBox(),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.cardGap),
        child: Row(
          children: [
            Icon(icon, size: AppSize.icon, color: AppColors.la700),
            const SizedBox(width: AppSpace.cardGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                  Text(value, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mở ứng dụng bản đồ của máy để chỉ đường.
Future<bool> openDirections(double lat, double lon) => launchUrl(
  Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lon'),
  mode: LaunchMode.externalApplication,
);

/// Ô "Khu sơ tán gần nhất", dùng vị trí máy. Chưa có quyền thì chờ người dùng bấm, không tự hỏi.
class ShelterBox extends ConsumerWidget {
  const ShelterBox({super.key, this.directions = openDirections});

  final Future<bool> Function(double lat, double lon) directions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(userLocationProvider);
    final nearest = ref.watch(nearestShelterProvider);
    final shelters = ref.watch(sheltersProvider);
    void locate() => ref.read(userLocationProvider.notifier).requestAndLocate();

    Widget box({required String title, String? detail, Widget? action}) => Container(
      padding: const EdgeInsets.all(AppSpace.cardGap),
      decoration: BoxDecoration(color: AppColors.la50, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.tent, size: AppSize.iconInBox, color: AppColors.la700),
                const SizedBox(width: AppSpace.cardGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Khu sơ tán gần nhất', style: AppText.caption.copyWith(color: AppColors.ink2)),
                      Text(title, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                      if (detail != null) Text(detail, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(height: AppSpace.cardGap), action],
        ],
      ),
    );

    Widget button(String label, IconData icon, VoidCallback onPressed) => SizedBox(
      width: double.infinity,
      child: AppButton(label: label, icon: icon, variant: AppButtonVariant.secondary, onPressed: onPressed),
    );

    if (shelters.hasError && !shelters.hasValue) {
      return box(title: 'Chưa tải được danh sách khu sơ tán', detail: 'Kéo xuống để tải lại khi có mạng.');
    }
    // Chỉ coi là đang tải khi chưa có giá trị; lúc tải lại thì giữ nội dung cũ.
    if (!location.hasValue || (location.value is LocationFound && !nearest.hasValue)) {
      return box(title: 'Đang tìm vị trí của bạn…');
    }
    return switch (location.value) {
      LocationNeedsAccess(access: LocationAccess.serviceOff) => box(
        title: 'Định vị của máy đang tắt',
        detail: 'Bật định vị rồi thử lại.',
        action: button('Thử lại', LucideIcons.refreshCw, locate),
      ),
      LocationNeedsAccess(access: LocationAccess.deniedForever) => box(
        title: 'App chưa được dùng vị trí',
        detail: 'Cho phép vị trí trong cài đặt máy để tìm khu sơ tán gần bạn.',
        action: button('Mở cài đặt', LucideIcons.settings, locate),
      ),
      LocationNeedsAccess() => box(
        title: 'Tìm khu sơ tán gần bạn',
        detail: 'App dùng vị trí của máy, không gửi đi đâu.',
        action: button('Dùng vị trí của tôi', LucideIcons.locateFixed, locate),
      ),
      LocationFound() when nearest.value != null => box(
        title: nearest.value!.shelter.name,
        detail: 'Cách ${fmtDistance(nearest.value!.meters)} theo vị trí máy',
        action: button('Chỉ đường', LucideIcons.navigation, () => _directions(context, nearest.value!.shelter)),
      ),
      _ => box(
        title: 'Chưa lấy được vị trí',
        detail: 'Thử lại khi ra chỗ thoáng.',
        action: button('Thử lại', LucideIcons.refreshCw, locate),
      ),
    };
  }

  Future<void> _directions(BuildContext context, Shelter s) async {
    final ok = await directions(s.lat, s.lon);
    if (!ok && context.mounted) showAppSnackBar(context, 'Không mở được ứng dụng bản đồ.');
  }
}
