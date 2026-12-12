import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/text.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/state_views.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/catalog.dart';
import '../../catalog/domain/areas.dart';
import '../../map/data/map_repository.dart';
import '../../news/presentation/search_field.dart';
import '../../permissions/permission_page.dart';

/// Danh sách dài hơn chừng này thì có ô tìm (mục 8).
const _searchFrom = 9;

/// Chọn thôn (mục 8, ảnh 21 và 22): danh sách xóm của danh mục, nút "Dùng vị trí của tôi", nút đáy [actionLabel].
/// [top]: phần trên tiêu đề (thanh bước của lần mở đầu, hoặc dòng quay lại).
class HamletChooser extends ConsumerStatefulWidget {
  const HamletChooser({super.key, required this.top, required this.actionLabel, required this.onDone});

  final Widget top;
  final String actionLabel;
  final ValueChanged<Hamlet> onDone;

  @override
  ConsumerState<HamletChooser> createState() => _HamletChooserState();
}

class _HamletChooserState extends ConsumerState<HamletChooser> {
  String? _selected;
  bool _locating = false;
  final _query = TextEditingController();

  /// Kết quả của "Dùng vị trí của tôi" khi không tự chọn được thôn.
  ({String? title, String text})? _notice;

  @override
  void initState() {
    super.initState();
    ref.read(myHamletProvider.future).then((name) {
      if (mounted && _selected == null) setState(() => _selected = name);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _useLocation(List<Hamlet> hamlets) async {
    setState(() {
      _locating = true;
      _notice = null;
    });
    final service = ref.read(locationServiceProvider);
    final prompt = ref.read(permissionPromptProvider);
    final access = await service.ask(({required blocked}) => prompt(AppPermission.location, blocked: blocked));
    final position = access == LocationAccess.granted ? await service.current() : null;
    final areas = position == null
        ? null
        : await ref.read(layerGeojsonProvider('xom').future).then<Json?>((c) => c.data, onError: (_) => null);
    if (!mounted) return;
    // Xóm theo tên (thuộc tính `ten` của lớp xom); không có trong danh sách thôn thì coi là ngoài xã.
    final name = position == null || areas == null ? null : hamletNameAt(areas, position);
    setState(() {
      _locating = false;
      // Tên trong xom.geojson và trong danh mục so theo sameHamlet; chọn đúng tên của danh mục.
      final match = name == null ? null : hamlets.where((h) => sameHamlet(h.name, name)).firstOrNull;
      if (match != null) {
        _selected = match.name;
        return;
      }
      _notice = switch (access) {
        LocationAccess.serviceOff => (
          title: null,
          text: 'Định vị của máy đang tắt. Chọn thôn của bạn trong danh sách.',
        ),
        LocationAccess.granted when position == null => (
          title: null,
          text: 'Chưa lấy được vị trí. Chọn thôn của bạn trong danh sách.',
        ),
        LocationAccess.granted when areas == null => (
          title: null,
          text: 'Chưa tải được ranh giới thôn. Chọn thôn của bạn trong danh sách.',
        ),
        LocationAccess.granted => (
          title: 'Bạn đang ở ngoài xã Cường Lợi',
          text: 'Chọn thôn của bạn trong danh sách dưới đây.',
        ),
        _ => null, // không cho dùng vị trí: người dùng vừa tự chọn "Để sau", không cần nói thêm
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    // Tải sẵn ranh giới thôn; Riverpod 3 cũng tạm dừng provider không ai nghe, nên phải nghe thì mới đọc được.
    ref.watch(layerGeojsonProvider('xom'));
    final hamlets = catalog.value?.data.hamlets;
    final q = foldVi(_query.text).trim();
    final shown = hamlets?.where((h) => q.isEmpty || foldVi(h.name).contains(q)).toList();
    final selected = hamlets?.where((h) => h.name == _selected).firstOrNull;
    final notice = _notice;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.section),
            children: [
              widget.top,
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.cardGap, AppSpace.screen, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(header: true, child: Text('Chọn thôn của bạn', style: AppText.h1)),
                    const SizedBox(height: AppSpace.gap),
                    Text('Để nhận cảnh báo đúng nơi bạn ở.', style: AppText.body.copyWith(color: AppColors.ink2)),
                    const SizedBox(height: AppSpace.section),
                    AppButton(
                      label: 'Dùng vị trí của tôi',
                      icon: LucideIcons.locateFixed,
                      variant: AppButtonVariant.secondary,
                      loading: _locating,
                      loadingLabel: 'Đang tìm vị trí…',
                      onPressed: hamlets == null ? null : () => _useLocation(hamlets),
                    ),
                    if (notice != null) ...[
                      const SizedBox(height: AppSpace.card),
                      _Notice(title: notice.title, text: notice.text),
                    ],
                    const SizedBox(height: AppSpace.card),
                    if (hamlets != null && hamlets.length >= _searchFrom) ...[
                      SearchField(
                        controller: _query,
                        hint: 'Tìm thôn, xóm',
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) {},
                        onClear: () => setState(_query.clear),
                      ),
                      const SizedBox(height: AppSpace.cardGap),
                    ],
                    if (shown != null)
                      shown.isEmpty
                          ? const EmptyState('Không có thôn, xóm nào khớp.')
                          : _List(
                              children: [
                                for (final h in shown)
                                  _HamletRow(
                                    name: h.name,
                                    selected: h.name == _selected,
                                    onPressed: () => setState(() => _selected = h.name),
                                  ),
                              ],
                            )
                    else if (catalog.hasError)
                      ErrorRetry(onRetry: () => ref.read(catalogProvider.notifier).refresh())
                    else
                      const _ListSkeleton(),
                  ],
                ),
              ),
            ],
          ),
        ),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: AppSize.barTextScaleMax,
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.base100,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            // Lần mở đầu không có thanh tab: tự chừa thanh nút của Android.
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.screen),
                child: SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    label: widget.actionLabel,
                    size: AppButtonSize.large,
                    onPressed: selected == null ? null : () => widget.onDone(selected),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Ô thông tin nền cham-50 (ảnh 22).
class _Notice extends StatelessWidget {
  const _Notice({required this.title, required this.text});

  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(AppSpace.cardGap),
      decoration: BoxDecoration(
        color: AppColors.cham50,
        border: Border.all(color: AppColors.cham100),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 3),
            child: Icon(LucideIcons.info, size: AppSize.icon, color: AppColors.info),
          ),
          const SizedBox(width: AppSpace.gap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) Text(title!, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                Text(text, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Thẻ trắng viền line, các dòng cách nhau bằng đường kẻ.
class _List extends StatelessWidget {
  const _List({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.base100,
      border: Border.all(color: AppColors.line),
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(height: 1), children[i]],
      ],
    ),
  );
}

class _HamletRow extends StatelessWidget {
  const _HamletRow({required this.name, required this.selected, required this.onPressed});

  final String name;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    radius: 0,
    selected: selected,
    semanticLabel: name,
    builder: (context, pressed) => Container(
      color: selected || pressed ? AppColors.cham50 : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.cardGap),
      child: Row(
        children: [
          _Radio(selected: selected),
          const SizedBox(width: AppSpace.cardGap),
          Expanded(
            child: Text(name, style: AppText.body.copyWith(fontWeight: selected ? FontWeight.w600 : null)),
          ),
        ],
      ),
    ),
  );
}

/// Vòng chọn 20: viền ink2, chọn thì viền và chấm primary.
class _Radio extends StatelessWidget {
  const _Radio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: AppSize.icon,
    height: AppSize.icon,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: selected ? AppColors.primary : AppColors.ink2, width: 2),
    ),
    child: selected
        ? const DecoratedBox(
            decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
          )
        : null,
  );
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: _List(
      children: [
        for (var i = 0; i < 6; i++)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.card),
            child: Row(
              children: [
                SkeletonBox(width: AppSize.icon, height: AppSize.icon, radius: AppSize.icon),
                SizedBox(width: AppSpace.cardGap),
                Expanded(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.4,
                    child: SkeletonBox(height: AppSize.skeletonLine),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Đổi thôn từ tab Thêm: cùng màn chọn thôn, nút "Lưu", lưu xong quay lại.
class HamletPage extends ConsumerWidget {
  const HamletPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => HamletChooser(
    top: const BackLink(label: 'Thêm', fallback: '/them'),
    actionLabel: 'Lưu',
    onDone: (h) async {
      await saveHamlet(ref, h);
      if (context.mounted) context.canPop() ? context.pop() : context.go('/them');
    },
  );
}
