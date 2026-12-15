import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/providers.dart';
import '../../../core/data/user_store.dart';
import '../../../core/location/location_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/uuid.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_chip.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/pressable.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/catalog.dart';
import '../../emergency/emergency_sheet.dart';
import '../../permissions/permission_page.dart';
import '../data/report_photos.dart';
import '../data/report_repository.dart';
import '../domain/report.dart';
import 'report_widgets.dart';

/// 7 loại sự việc (`PhanAnh::LOAI`), dùng khi chưa tải được danh mục lần nào.
const fallbackReportTypes = [
  CodeName('sat-lo', 'Sạt lở đất đá'),
  CodeName('lu-quet', 'Lũ quét lũ ống'),
  CodeName('ngap-ung', 'Ngập úng'),
  CodeName('duong-chia-cat', 'Đường bị chia cắt'),
  CodeName('cay-do-dien-dut', 'Cây đổ điện đứt'),
  CodeName('nha-hu-hai', 'Nhà cửa hư hại'),
  CodeName('khac', 'Khác'),
];

/// Mục 5: form gửi phản ánh. Mọi thay đổi lưu ngay vào bản nháp (kèm Idempotency-Key và ảnh).
class ReportFormPage extends ConsumerStatefulWidget {
  const ReportFormPage({super.key});

  @override
  ConsumerState<ReportFormPage> createState() => _ReportFormPageState();
}

class _ReportFormPageState extends ConsumerState<ReportFormPage> {
  ReportForm? _f;
  final _text = TextEditingController();
  final _place = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _hamlet = TextEditingController();
  final _keys = {
    for (final k in ['vi_tri', 'loai', 'mo_ta', 'anh', 'ho_ten', 'so_dien_thoai', 'form']) k: GlobalKey(),
  };

  Map<String, String> _errors = {};
  Set<int> _badPhotos = {};
  String? _formError;
  bool _locating = false;
  String? _locationNote;
  int _compressing = 0;
  bool _sending = false;
  Timer? _save;

  UserStore get _store => ref.read(userStoreProvider);
  ReportPhotos get _photos => ref.read(reportPhotosProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Số ảnh tối đa (`anh_toi_da` của danh mục).
  int get _maxPhotos => ref.read(catalogProvider).value?.data.maxReportPhotos ?? defaultMaxReportPhotos;

  /// Mở bản nháp đang có; chưa có thì tạo bản mới với Idempotency-Key mới và lưu ngay.
  Future<void> _load() async {
    final j = await _store.read(UserKey.draft);
    var f = j is Json ? ReportForm.fromJson(j) : null;
    if (f == null) {
      final hamlet = await ref.read(myHamletProvider.future).catchError((_) => null);
      f = ReportForm(key: uuidV4(), hamletName: hamlet);
      await _store.write(UserKey.draft, f.toJson());
    }
    // Ảnh có tên trong bản nháp mà chưa kịp chuyển khỏi thư mục tạm (tắt app đúng lúc đó): bỏ khỏi bản nháp.
    final missing = [
      for (final p in f.photos)
        if (!await _photos.exists(p)) p,
    ];
    if (missing.isNotEmpty) {
      f.photos.removeWhere(missing.contains);
      await _store.write(UserKey.draft, f.toJson());
    }
    if (!mounted) return;
    _text.text = f.text;
    _place.text = f.place;
    _name.text = f.name;
    _phone.text = f.phone;
    _hamlet.text = f.hamletName ?? '';
    for (final c in [_text, _place, _name, _phone]) {
      c.addListener(_onTyped);
    }
    setState(() {
      _f = f;
      _showServerErrors(f!.fieldErrors, f.error);
    });
    final lost = await _photos.lost().catchError((_) => const <String>[]);
    if (lost.isNotEmpty) await _addPhotos(lost);
  }

  @override
  void dispose() {
    if (_save?.isActive ?? false) {
      _save!.cancel();
      _saveNow();
    }
    for (final c in [_text, _place, _name, _phone, _hamlet]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onTyped() {
    final f = _f!;
    f
      ..text = _text.text
      ..place = _place.text
      ..name = _name.text
      ..phone = _phone.text;
    _scheduleSave();
  }

  void _scheduleSave() {
    if (_sending) return;
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 400), _saveNow);
  }

  Future<void> _saveNow() => _store.write(UserKey.draft, _f!.toJson());

  void _change(VoidCallback edit) {
    setState(edit);
    _scheduleSave();
  }

  // --- Vị trí ---

  Future<void> _locate() async {
    final service = ref.read(locationServiceProvider);
    setState(() {
      _locating = true;
      _locationNote = null;
    });
    final prompt = ref.read(permissionPromptProvider);
    final access = await service.ask(({required blocked}) => prompt(AppPermission.location, blocked: blocked));
    GpsFix? fix;
    if (access == LocationAccess.granted) fix = await service.fix();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _locationNote = switch (access) {
        LocationAccess.serviceOff => 'Định vị của máy đang tắt. Bật định vị hoặc ghi địa điểm cụ thể.',
        LocationAccess.deniedForever => 'App chưa được dùng vị trí. Mở cài đặt để cho phép, hoặc ghi địa điểm cụ thể.',
        LocationAccess.askable => 'Chưa có quyền vị trí. Ghi địa điểm cụ thể bên dưới.',
        LocationAccess.granted when fix == null =>
          'Chưa lấy được vị trí. Thử lại ở chỗ thoáng, hoặc ghi địa điểm cụ thể.',
        _ => null,
      };
    });
    if (fix != null) {
      _change(() {
        _f!
          ..position = fix
          ..locatedAt = ref.read(clockProvider)();
        _errors.remove('vi_tri');
      });
    }
  }

  Future<void> _pickHamlet(List<Hamlet> hamlets) async {
    final picked = await showAppSheet<Hamlet>(
      context,
      title: 'Thôn, xóm',
      builder: (context) => Column(
        children: [
          for (final h in hamlets)
            Pressable(
              onPressed: () => Navigator.pop(context, h),
              radius: 0,
              selected: h.name == _f!.hamletName,
              semanticLabel: h.name,
              builder: (context, pressed) => Container(
                color: pressed ? AppColors.cham50 : null,
                padding: const EdgeInsets.symmetric(vertical: AppSpace.cardGap),
                child: Row(
                  children: [
                    Expanded(child: Text(h.name, style: AppText.body)),
                    if (h.name == _f!.hamletName)
                      const Icon(LucideIcons.check, size: AppSize.icon, color: AppColors.primary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (picked != null) {
      _hamlet.text = picked.name;
      _change(() => _f!.hamletName = picked.name);
    }
  }

  // --- Ảnh ---

  static const _cameraExplainedKey = 'da_giai_thich_may_anh';

  Future<void> _pick({required bool camera}) async {
    final room = _maxPhotos - _f!.photos.length - _compressing;
    if (room <= 0) return;
    final prompt = ref.read(permissionPromptProvider);
    // iOS: lần đầu bấm "Chụp ảnh" thì giải thích trước hộp thoại của hệ điều hành (mục 17). Android không cần:
    // app không khai báo quyền CAMERA, máy ảnh mở qua ứng dụng máy ảnh của máy. Thư viện ảnh không cần quyền.
    var justAsked = false;
    if (camera && defaultTargetPlatform == TargetPlatform.iOS) {
      final settings = await _store.read(UserKey.settings);
      if (!mounted) return;
      if (settings is! Map || settings[_cameraExplainedKey] != true) {
        if (!await prompt(AppPermission.camera, blocked: false)) return;
        await _store.write(UserKey.settings, {if (settings is Map) ...settings, _cameraExplainedKey: true});
        justAsked = true;
      }
    }
    List<String> raw;
    try {
      raw = await _photos.pick(camera: camera, limit: room);
    } on PlatformException catch (e) {
      // iOS không hỏi lại quyền đã bị từ chối: chỉ còn mở cài đặt. Vừa từ chối xong thì thôi, không hỏi dồn.
      if (e.code == 'camera_access_denied') {
        if (!justAsked && await prompt(AppPermission.camera, blocked: true)) {
          await ref.read(locationServiceProvider).openSettings(); // mở trang cài đặt của app, không riêng vị trí
        }
        return;
      }
      if (mounted) {
        showAppSnackBar(
          context,
          camera ? 'Không mở được máy ảnh. Kiểm tra quyền máy ảnh của app.' : 'Không mở được thư viện ảnh.',
        );
      }
      return;
    }
    if (raw.length > room) {
      setState(() => _errors['anh'] = 'Chỉ gửi được tối đa 4 ảnh.');
      raw = raw.take(room).toList();
    } else {
      setState(() => _errors.remove('anh'));
    }
    await _addPhotos(raw);
  }

  Future<void> _addPhotos(List<String> raw) async {
    final f = _f!;
    setState(() => _compressing += raw.length);
    for (final r in raw) {
      try {
        final temp = await _photos.store(f.key, r);
        if (!mounted) return;
        // Chuyển ảnh xong mới ghi tên vào bản nháp và vẽ ô ảnh: ô ảnh không bao giờ đọc một tệp chưa có.
        // shortcut: tắt app đúng giữa hai bước thì ảnh sót trong thư mục của phản ánh, không ai dọn; thêm dọn nếu gặp.
        final name = _photos.finalName(f.key, temp);
        await _photos.commit(temp, name);
        f.photos.add(name);
        _save?.cancel();
        await _saveNow();
        if (mounted) setState(() {});
      } catch (_) {
        if (mounted) showAppSnackBar(context, 'Không đọc được một ảnh. Chọn ảnh khác.');
      } finally {
        if (mounted) setState(() => _compressing--);
      }
    }
  }

  Future<void> _removePhoto(int i) async {
    final name = _f!.photos[i];
    _change(() {
      _f!.photos.removeAt(i);
      _badPhotos = {};
      _errors.remove('anh');
    });
    await _photos.delete([name]);
  }

  // --- Gửi ---

  void _showServerErrors(Map<String, String> fieldErrors, String? message) {
    _errors = {};
    _badPhotos = {};
    for (final e in fieldErrors.entries) {
      final field = formFieldOf(e.key);
      if (field.isEmpty) continue;
      _errors[field] ??= e.value;
      final i = e.key.startsWith('anh.') ? int.tryParse(e.key.substring(4)) : null;
      if (i != null) _badPhotos.add(i);
    }
    _formError = _errors.isEmpty ? message : null;
  }

  Future<void> _submit() async {
    final f = _f!;
    _onTyped();
    _save?.cancel();
    final errors = validateReport(f, maxPhotos: _maxPhotos);
    if (errors.isNotEmpty || _compressing > 0) {
      setState(() {
        _errors = errors;
        _badPhotos = {};
        _formError = errors.isEmpty ? 'Đang nén ảnh, chờ một chút rồi gửi.' : null;
      });
      _focusFirstError();
      return;
    }
    setState(() {
      _errors = {};
      _formError = null;
      _sending = true;
    });
    final reports = ref.read(reportsProvider.notifier);
    await reports.enqueue(f, ref.read(clockProvider)());
    final result = await reports.send(f.key, interactive: true);
    if (!mounted) return;
    switch (result) {
      case Sent(:final code):
        context.go('/them/phan-anh-xong?ma=$code');
      case Queued():
        context.go(
          '/them/phan-anh-da-luu?luc=${Uri.encodeQueryComponent(f.savedAt!.toIso8601String())}'
          '&anh=${f.photos.length}',
        );
      case RateLimited():
        await reports.toDraft(f.key);
        setState(() {
          _sending = false;
          _formError = 'Bạn vừa gửi nhiều phản ánh. Thử lại sau ít phút.';
        });
        _focusFirstError();
      case Rejected(:final message, :final fieldErrors):
        await reports.toDraft(f.key);
        setState(() {
          _sending = false;
          _showServerErrors(fieldErrors, message ?? 'Máy chủ không nhận phản ánh này.');
        });
        _focusFirstError();
    }
  }

  /// Cuộn tới ô lỗi đầu tiên và đọc câu lỗi đó.
  void _focusFirstError() {
    final first = _keys.keys.firstWhere((k) => _errors.containsKey(k), orElse: () => 'form');
    final message = _errors[first] ?? _formError;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[first]!.currentContext;
      if (ctx == null || !ctx.mounted) return;
      Scrollable.ensureVisible(ctx, alignment: 0.1, duration: const Duration(milliseconds: 300));
      if (message != null) SemanticsService.sendAnnouncement(View.of(ctx), message, TextDirection.ltr);
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = _f;
    final catalog = ref.watch(catalogProvider).value?.data;
    final sentTypes = catalog?.reportTypes ?? const <CodeName>[];
    final types = sentTypes.isEmpty ? fallbackReportTypes : sentTypes;
    final hamlets = catalog?.hamlets ?? const <Hamlet>[];

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.section),
      children: [
        const BackLink(label: 'Thêm', fallback: '/them'),
        const _DangerStrip(),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.card, AppSpace.screen, AppSpace.cardGap),
          child: Semantics(header: true, child: Text('Gửi phản ánh', style: AppText.h1)),
        ),
        if (f == null)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.screen),
            child: SizedBox(height: AppSize.textAreaMin),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _locationGroup(f, hamlets),
                const SizedBox(height: AppSpace.cardGap),
                _contentGroup(f, types),
                const SizedBox(height: AppSpace.cardGap),
                _photoGroup(f),
                const SizedBox(height: AppSpace.cardGap),
                FormGroup(
                  title: 'Liên hệ (không bắt buộc)',
                  children: [
                    AppTextField(
                      key: _keys['ho_ten'],
                      label: 'Họ tên',
                      controller: _name,
                      placeholder: 'Không bắt buộc',
                      error: _errors['ho_ten'],
                    ),
                    const SizedBox(height: AppSpace.cardGap),
                    AppTextField(
                      key: _keys['so_dien_thoai'],
                      label: 'Số điện thoại',
                      controller: _phone,
                      placeholder: 'Ví dụ 0912345678',
                      keyboardType: TextInputType.phone,
                      error: _errors['so_dien_thoai'],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.cardGap),
                if (_formError != null) ...[
                  KeyedSubtree(key: _keys['form'], child: FieldError(_formError!)),
                  const SizedBox(height: AppSpace.cardGap),
                ],
                AppButton(label: 'Gửi phản ánh', icon: LucideIcons.send, loading: _sending, onPressed: _submit),
                const SizedBox(height: AppSpace.gap),
                Text(
                  'Bản nháp được lưu trên máy, kể cả ảnh.',
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _locationGroup(ReportForm f, List<Hamlet> hamlets) {
    final pos = f.position;
    return FormGroup(
      key: _keys['vi_tri'],
      title: 'Vị trí',
      children: [
        AppButton(
          label: 'Dùng vị trí hiện tại',
          icon: LucideIcons.mapPin,
          variant: AppButtonVariant.secondary,
          loading: _locating,
          loadingLabel: 'Đang lấy vị trí…',
          onPressed: _locate,
        ),
        if (pos != null && !_locating) ...[
          const SizedBox(height: AppSpace.gap),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(LucideIcons.check, size: AppSize.chipIcon, color: AppColors.success),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Đã lấy vị trí${f.locatedAt == null ? '' : ' lúc ${hhmm(f.locatedAt!)}'}, '
                  'sai số ${pos.accuracy.round()} m',
                  style: AppText.fieldLabel.copyWith(color: AppColors.success),
                ),
              ),
            ],
          ),
        ],
        if (_locationNote != null) ...[
          const SizedBox(height: AppSpace.gap),
          Text(_locationNote!, style: AppText.bodySm.copyWith(color: AppColors.ink2)),
        ],
        const SizedBox(height: AppSpace.cardGap),
        AppTextField(
          label: 'Thôn, xóm',
          controller: _hamlet,
          placeholder: hamlets.isEmpty ? 'Chưa tải được danh sách thôn' : 'Chọn thôn, xóm',
          readOnly: true,
          enabled: hamlets.isNotEmpty,
          suffixIcon: LucideIcons.chevronDown,
          onTap: () => _pickHamlet(hamlets),
        ),
        const SizedBox(height: AppSpace.cardGap),
        AppTextField(
          label: 'Mô tả địa điểm',
          controller: _place,
          placeholder: 'Ví dụ: gần cầu tràn Khu vực 2',
          helper: 'Bắt buộc khi không có toạ độ.',
          error: _errors['vi_tri'],
        ),
      ],
    );
  }

  Widget _contentGroup(ReportForm f, List<CodeName> types) {
    return FormGroup(
      title: 'Nội dung',
      children: [
        KeyedSubtree(
          key: _keys['loai'],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              fieldLabel('Loại sự việc', required: true),
              const SizedBox(height: AppSpace.gap),
              Wrap(
                spacing: AppSpace.gap,
                children: [
                  for (final t in types)
                    AppChip(
                      label: t.name,
                      selected: f.type?.key == t.key,
                      onPressed: () => _change(() {
                        f.type = t;
                        _errors.remove('loai');
                      }),
                    ),
                ],
              ),
              if (_errors['loai'] != null) FieldError(_errors['loai']!),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.cardGap),
        KeyedSubtree(
          key: _keys['mo_ta'],
          child: AppTextField(
            label: 'Mô tả sự việc',
            required: true,
            controller: _text,
            placeholder: 'Sự việc xảy ra thế nào, ảnh hưởng tới ai…',
            helper: 'Từ 10 đến 3000 ký tự.',
            multiline: true,
            error: _errors['mo_ta'],
          ),
        ),
      ],
    );
  }

  Widget _photoGroup(ReportForm f) {
    final count = f.photos.length + _compressing;
    return FormGroup(
      key: _keys['anh'],
      title: 'Ảnh hiện trường',
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final size = (c.maxWidth - AppSpace.gap * (_maxPhotos - 1)) / _maxPhotos;
            return Wrap(
              spacing: AppSpace.gap,
              runSpacing: AppSpace.gap,
              children: [
                for (var i = 0; i < f.photos.length; i++)
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ReportPhoto(f.photos[i], size: size, error: _badPhotos.contains(i)),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Pressable(
                          onPressed: () => _removePhoto(i),
                          semanticLabel: 'Bỏ ảnh thứ ${i + 1}',
                          builder: (context, pressed) => Container(
                            margin: const EdgeInsets.all(AppSpace.xs),
                            decoration: BoxDecoration(
                              color: pressed ? AppColors.ink : AppColors.ink2,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(2),
                            child: const Icon(LucideIcons.x, size: AppSize.chipIcon, color: AppColors.base100),
                          ),
                        ),
                      ),
                    ],
                  ),
                for (var i = 0; i < _compressing; i++) PhotoBusyTile(size: size),
                if (count < _maxPhotos) ...[
                  AddPhotoTile(
                    icon: LucideIcons.camera,
                    label: 'Chụp ảnh',
                    size: size,
                    onPressed: () => _pick(camera: true),
                  ),
                  AddPhotoTile(
                    icon: LucideIcons.images,
                    label: 'Thư viện',
                    size: size,
                    onPressed: () => _pick(camera: false),
                  ),
                ],
              ],
            );
          },
        ),
        if (_errors['anh'] != null)
          FieldError(_errors['anh']!)
        else
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.gap),
            child: Text(
              count == 0
                  ? 'Tối đa 4 ảnh. App nén ảnh trước khi gửi.'
                  : 'Đã chọn $count/$_maxPhotos ảnh. App nén ảnh trước khi gửi.',
              style: AppText.caption.copyWith(color: AppColors.muted),
            ),
          ),
      ],
    );
  }
}

/// Dải "Đang nguy hiểm? Gọi 112" luôn ở đầu form.
class _DangerStrip extends StatelessWidget {
  const _DangerStrip();

  @override
  Widget build(BuildContext context) => Container(
    color: CapLevel.c3.soft,
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen, vertical: AppSpace.xs),
    child: Row(
      children: [
        Icon(LucideIcons.phone, size: AppSize.icon, color: CapLevel.c3.ink),
        const SizedBox(width: AppSpace.gap),
        Expanded(
          child: Text('Đang nguy hiểm? Gọi 112', style: AppText.button.copyWith(color: CapLevel.c3.ink)),
        ),
        AppButton(
          label: 'Gọi 112',
          variant: AppButtonVariant.danger,
          size: AppButtonSize.small,
          onPressed: () async {
            final ok = await dialNumber('112').catchError((_) => false);
            if (!ok && context.mounted) {
              showAppSnackBar(context, 'Không mở được ứng dụng gọi điện. Hãy bấm số 112 trên máy.');
            }
          },
        ),
      ],
    ),
  );
}
