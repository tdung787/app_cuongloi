import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/cached_loader.dart';
import '../../../core/data/providers.dart';
import '../../../core/location/location_service.dart';
import '../../../core/network/json_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_chip.dart';
import '../../danger/data/danger_repository.dart';
import '../../danger/presentation/danger_strip.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../data/forecast_repository.dart';
import '../data/map_prefs.dart';
import '../data/map_repository.dart';
import '../domain/forecast.dart';
import '../domain/map_index.dart';
import '../domain/map_point.dart';
import '../../../core/utils/text.dart';
import '../../catalog/domain/areas.dart';
import '../../weather/data/weather_repository.dart';
import '../../weather/domain/weather.dart';
import '../../weather/domain/weather_text.dart';
import 'map_sheets.dart';
import 'layer_sheet.dart';
import 'legend_sheet.dart';
import 'map_canvas.dart';
import 'point_sheet.dart';
import 'timeline_bar.dart';

/// Khung cả xã khi chưa tải được danh sách lớp (lấy từ `extent` của `/api/ban-do/lop`).
const _communeExtent = (west: 106.113584, south: 22.248206, east: 106.246215, north: 22.386972);

/// Màn Bản đồ (đặc tả mục 2, bố cục theo quyết định 3): bản đồ chiếm trọn chỗ giữa thanh tiêu đề và thanh tab,
/// dải chip thiên tai nổi trên cùng, cột 4 nút nổi bên phải, thanh thời gian ở đáy khi có lớp lưới.
class MapPage extends ConsumerStatefulWidget {
  const MapPage({super.key, this.layer});

  /// Lớp lưới mở từ liên kết (`/ban-do?lop=sat_lo`, nút "Xem trên bản đồ" của bản tin cảnh báo).
  final String? layer;

  @override
  ConsumerState<MapPage> createState() => _MapPageState();
}

class _MapPageState extends ConsumerState<MapPage> {
  MapCanvasController? _canvas;

  /// Giờ đang xem trên thanh thời gian; null là mốc hiện tại.
  DateTime? _viewTime;
  bool _expanded = false;
  Timer? _play;
  int _speed = 1;
  MapPoint? _selected;

  /// Chỗ vừa chạm khi đang bật lớp lưới: thẻ giá trị của ô tại đó (theo mốc đang xem).
  LatLon? _probe;

  /// Lớp lưới đang hiện: giữ ảnh mốc trước trong lúc tải mốc sau, để kéo thanh thời gian không nháy.
  GridLayer? _shownGrid;

  /// Lớp và các mốc đang xem, cho nhịp phát.
  ({ForecastLayer layer, List<ForecastFrame> frames, int index})? _timeline;

  final _memo = <String, (Object?, Object?)>{};

  /// Chỉ dựng lại khi [key] đổi: lớp vẽ bản đồ so sánh danh sách theo tham chiếu.
  T _keep<T>(String slot, Object? key, T Function() build) {
    final hit = _memo[slot];
    if (hit != null && hit.$1 == key) return hit.$2 as T;
    final v = build();
    _memo[slot] = (key, v);
    return v;
  }

  /// App chạy nền thì dừng phát; quay lại vẫn ở mốc đang xem, không tự phát tiếp.
  late final _lifecycle = AppLifecycleListener(onHide: () => setState(_stop));

  @override
  void initState() {
    super.initState();
    _lifecycle;
    if (widget.layer case final l?) WidgetsBinding.instance.addPostFrameCallback((_) => _openLayer(l));
    // Điểm được chọn trước khi màn Bản đồ dựng lần đầu (nút "Xem" trên dải vùng nguy hiểm của Trang chủ).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(mapFocusProvider) case final hit?) {
        ref.read(mapFocusProvider.notifier).set(null);
        _focus(hit);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Rời tab Bản đồ (nhánh của tab tắt TickerMode khi bị ẩn): dừng phát, giữ mốc đang xem.
    if (!TickerMode.valuesOf(context).enabled) _stop();
  }

  @override
  void didUpdateWidget(MapPage old) {
    super.didUpdateWidget(old);
    if (widget.layer != old.layer && widget.layer != null) _openLayer(widget.layer!);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _play?.cancel();
    super.dispose();
  }

  MapPrefsNotifier get _prefs => ref.read(mapPrefsProvider.notifier);

  void _openLayer(String key) {
    _stop();
    _probe = null;
    _viewTime = null;
    _prefs.change((p) => p.copyWith(layer: () => key));
  }

  void _toggleLayer(String key) {
    _stop();
    _probe = null;
    _prefs.change((p) => p.copyWith(layer: () => p.layer == key ? null : key));
  }

  void _stop() {
    _play?.cancel();
    _play = null;
  }

  void _togglePlay() {
    final t = _timeline;
    if (t == null) return;
    if (_play != null) return setState(_stop);
    if (t.index >= t.frames.length - 1) _viewTime = t.frames.first.time; // ở mốc cuối: phát lại từ đầu
    _startTimer();
    setState(() {});
  }

  void _startTimer() {
    _play?.cancel();
    _play = Timer.periodic(Duration(milliseconds: 1000 ~/ _speed), (_) => _tick());
  }

  /// Sang mốc sau khi giá trị của nó đã tải xong (mạng chậm thì chờ, không nhảy cóc); tải trước mốc kế tiếp.
  void _tick() {
    final t = _timeline;
    if (t == null || t.index + 1 >= t.frames.length) return setState(_stop);
    final values = ref.read(forecastValuesProvider);
    final next = t.frames[t.index + 1];
    if (!values.has(t.layer, next)) {
      values.load(t.layer, next).ignore();
      return;
    }
    if (t.index + 2 < t.frames.length) values.load(t.layer, t.frames[t.index + 2]).ignore();
    setState(() => _viewTime = next.time);
  }

  /// Mở chi tiết điểm; bản đồ dời để điểm nằm giữa phần còn thấy phía trên bảng (ảnh 03).
  Future<void> _openPoint(MapPoint p) async {
    setState(() => _selected = p);
    await _canvas?.moveTo(p.position);
    if (!mounted) return;
    await showPointSheet(context, p, hamlet: ref.read(pointHamletsProvider)[p.key]);
    if (mounted) setState(() => _selected = null);
  }

  Future<void> _focus(MapSearchHit hit) async {
    switch (hit) {
      case PointHit(:final point):
        if (!ref.read(shownLayersProvider).contains(point.kind.layer)) {
          await _prefs.change((p) => p.withLayer(point.kind.layer, true));
        }
        setState(() => _selected = point); // thu phần bản đồ còn thấy trước khi bay tới
        await _canvas?.moveTo(point.position, pointZoom);
        if (mounted) await _openPoint(point);
      case CoordHit(:final position):
        await _canvas?.moveTo(position, pointZoom);
      case HamletHit(:final bounds):
        if (!ref.read(shownLayersProvider).contains('xom')) {
          await _prefs.change((p) => p.withLayer('xom', true));
        }
        await _canvas?.fitBounds(bounds);
    }
  }

  /// Điểm của lớp vẽ theo kiểu máy chủ: thẻ thông tin theo `fields` của lớp.
  void _openFeature(OverlayLayer layer, OverlayFeature feature) => showMapSheet<void>(
    context,
    builder: (_) => FeatureSheet(
      title: layer.titleOf(feature),
      layerLabel: layer.meta.label,
      rows: featureRows(feature.props, layer.meta.fields, skip: layer.meta.labelField ?? 'ten'),
    ),
  );

  /// Nhãn thời tiết: mở màn Thời tiết ở điểm đo đó (điểm của `/api/thoi-tiet` cùng tên).
  Future<void> _openWeather(WeatherPin pin) async {
    final report = ref.read(weatherProvider(null)).value?.data;
    final point = report?.points.where((p) => sameHamlet(p.name, pin.name)).firstOrNull;
    if (point != null) await ref.read(selectedPointProvider.notifier).select(point.id);
    if (mounted) context.go('/thoi-tiet');
  }

  Future<void> _locate() async {
    await ref.read(userLocationProvider.notifier).requestAndLocate();
    if (!mounted) return;
    switch (ref.read(userLocationProvider).value) {
      case LocationFound(:final position):
        await _canvas?.moveTo(position, myLocationZoom);
      case LocationNeedsAccess(access: LocationAccess.serviceOff):
        showAppSnackBar(context, 'Định vị của máy đang tắt. Bật định vị rồi thử lại.');
      case LocationUnavailable():
        showAppSnackBar(context, 'Chưa lấy được vị trí. Thử lại ở chỗ thoáng hơn.');
      default: // từ chối: người dùng đã chọn "Để sau"
    }
  }

  static bool _isOffline(AsyncValue<Cached<Object?>> v) =>
      (v.value?.offline ?? false) ||
      (v.error is ApiException && (v.error! as ApiException).kind == ApiErrorKind.offline);

  @override
  Widget build(BuildContext context) {
    ref.listen(mapFocusProvider, (_, hit) {
      if (hit == null) return;
      ref.read(mapFocusProvider.notifier).set(null);
      _focus(hit);
    });

    final prefsAsync = ref.watch(mapPrefsProvider);
    if (!prefsAsync.hasValue) return const ColoredBox(color: AppColors.mapLand);
    final prefs = prefsAsync.value!;

    final mapIndex = ref.watch(mapIndexProvider);
    final forecast = ref.watch(forecastIndexProvider);
    final pointsAsync = ref.watch(mapPointsProvider);
    final shown = ref.watch(shownLayersProvider);
    final borderLayer = ref.watch(layerGeojsonProvider('ranh-gioi'));
    final border = shown.contains('ranh-gioi') ? borderLayer.value?.data : null;
    final xom = shown.contains('xom') ? ref.watch(layerGeojsonProvider('xom')).value?.data : null;
    // Lớp geojson khác của máy chủ đang bật (dân cư, lớp mới): vẽ theo kiểu máy chủ.
    final overlayLayers = [
      for (final l in ref.watch(geojsonLayersProvider))
        if (!builtInLayers.contains(l.key) && shown.contains(l.key)) l,
    ];
    final overlayData = [for (final l in overlayLayers) ref.watch(layerGeojsonProvider(l.key)).value?.data];
    final showsWeather = shown.contains(weatherLayerKey);
    final pointsNow = showsWeather ? ref.watch(pointsNowProvider).value?.data : null;
    // Điểm của /api/thoi-tiet (có id) để chạm nhãn thì mở đúng điểm trên màn Thời tiết.
    if (showsWeather) ref.watch(weatherProvider(null));
    final location = ref.watch(userLocationProvider).value;
    final user = location is LocationFound ? location.position : null;
    final danger = ref.watch(dangerProvider);
    final severeFlood = ref.watch(severeFloodPointsProvider);
    final noKey = ref.watch(mapsKeyProvider).value == false;
    final offline = _isOffline(mapIndex) || _isOffline(forecast);

    // Lớp lưới và mốc đang xem. Mất mạng thì ẩn lớp dự báo (vẫn nhớ lớp đã chọn để bật lại khi có mạng).
    final index = forecast.value?.data;
    final layer = offline ? null : index?.layer(prefs.layer);
    final frames = layer == null ? const <ForecastFrame>[] : index!.framesOf(layer);
    if (frames.isEmpty) _stop();
    final fi = frames.isEmpty ? -1 : index!.frameAt(layer!, _viewTime ?? index.now ?? ref.read(clockProvider)());
    _timeline = fi < 0 ? null : (layer: layer!, frames: frames, index: fi);

    Widget? status;
    if (fi >= 0) {
      final grid = ref.watch(forecastGridProvider);
      final values = ref.watch(forecastFrameValuesProvider((layer!, frames[fi])));
      if (grid.value case final g?) {
        if (values.value case final v?) _shownGrid = _keep('grid', (g, v, layer), () => GridLayer(g, v, layer));
      }
      if (_shownGrid?.layer != layer) _shownGrid = null;
      if (grid.hasError || values.hasError) {
        status = _Retry(
          onPressed: () {
            if (grid.hasError) ref.invalidate(forecastGridProvider);
            ref.invalidate(forecastFrameValuesProvider((layer, frames[fi])));
          },
        );
      } else if (values.hasValue && values.value == null) {
        status = Text('Chưa có số liệu ở mốc này.', style: AppText.bodySm.copyWith(color: AppColors.muted));
      } else if (_shownGrid == null) {
        status = Text('Đang tải lớp dự báo…', style: AppText.bodySm.copyWith(color: AppColors.muted));
      }
    } else {
      _shownGrid = null;
    }

    final scene = MapScene(
      extent: _keep('extent', mapIndex.value?.data, () {
        final e = mapIndex.value?.data.extent;
        return e == null ? _communeExtent : (west: e[0], south: e[1], east: e[2], north: e[3]);
      }),
      border: _keep('border', border, () {
        final g = border;
        return [
          for (final f in (g?['features'] as List?) ?? const [])
            ...ringsOf((f as Map)['geometry'] as Map<String, Object?>?),
        ];
      }),
      hamlets: _keep('hamlets', xom, () {
        return [
          for (final f in (xom?['features'] as List?) ?? const [])
            if (ringsOf((f as Map)['geometry'] as Map<String, Object?>?) case final rings when rings.isNotEmpty)
              // Tên thôn: thuộc tính `ten` của lớp xom, trùng tên thôn trong danh mục.
              HamletShape(textOf((f['properties'] as Map?)?['ten']) ?? '', rings),
        ];
      }),
      points: _keep('points', (pointsAsync.value, shown), () {
        final order = Pending.pointRisk.keys.toList();
        int rank(MapPoint p) => p.kind == PointKind.shelter ? -2 : (p.level == null ? -1 : order.indexOf(p.level!));
        // Khu sơ tán vẽ dưới, điểm nguy cơ cao vẽ trên cùng.
        return [
          for (final p in pointsAsync.value ?? const <MapPoint>[])
            if (shown.contains(p.kind.layer)) p,
        ]..sort((a, b) => rank(a).compareTo(rank(b)));
      }),
      overlays: _keep('overlays', Object.hashAll([...overlayLayers, ...overlayData]), () {
        return [
          for (final (i, l) in overlayLayers.indexed)
            if (overlayData[i] case final g?) OverlayLayer(l, g),
        ];
      }),
      weather: _keep('weather', pointsNow, () {
        return [
          for (final p in pointsNow ?? const <PointNow>[])
            if ((p.lat, p.lon, p.temp) case (final lat?, final lon?, final temp?))
              WeatherPin(name: p.name, lat: lat, lon: lon, temp: temp, icon: meteoconIcon(p.icon ?? '')),
        ];
      }),
      probe: _shownGrid == null ? null : _probe,
      selected: _selected,
      grid: _shownGrid,
      user: user,
      userLevel: danger?.level,
      severeFlood: severeFlood,
      base: prefs.base,
      offline: offline,
    );

    final timelineHeight = fi < 0
        ? 0.0
        : !_expanded
        ? Pending.timelineCollapsed
        : (layer!.period == ForecastPeriod.gio
              ? Pending.timelineExpanded
              : Pending.timelineRow * 2 + Pending.timelinePad);

    final savedAt = (borderLayer.value ?? mapIndex.value)?.savedAt;
    final banner = noKey
        ? const _Banner(
            icon: LucideIcons.info,
            text: 'Chưa cài khoá Google Maps nên không tải được bản đồ nền. Điểm và ranh giới vẫn xem được.',
          )
        : offline
        ? _Banner(
            icon: LucideIcons.wifiOff,
            // Có sóng lại giữa chừng: tải lại để hiện bản đồ nền và lớp dự báo, không phải chờ mở lại app.
            action: AppButton(
              label: 'Thử lại',
              variant: AppButtonVariant.text,
              size: AppButtonSize.small,
              onPressed: () {
                ref.read(mapIndexProvider.notifier).refresh();
                ref.read(forecastIndexProvider.notifier).refresh();
              },
            ),
            text:
                'Không có mạng. Bản đồ nền không tải được.'
                '${savedAt == null || pointsAsync.value == null ? '' : ' Điểm và ranh giới đã lưu lúc ${hhmmDdmm(savedAt)}.'}',
          )
        : pointsAsync.hasError && !pointsAsync.hasValue
        ? _Banner(
            icon: LucideIcons.triangleAlert,
            text: 'Chưa tải được điểm và ranh giới.',
            action: AppButton(
              label: 'Thử lại',
              variant: AppButtonVariant.text,
              size: AppButtonSize.small,
              onPressed: () => ref.read(mapIndexProvider.notifier).refresh(),
            ),
          )
        : null;

    return LayoutBuilder(
      builder: (context, box) => Stack(
        children: [
          Positioned.fill(
            child: ref.watch(mapCanvasProvider)(
              MapCanvasArgs(
                scene: scene,
                // Đang mở chi tiết điểm: phần dưới bị bảng che, tâm nhìn dời lên phần còn thấy.
                padding: EdgeInsets.only(
                  top: Pending.mapChipRow,
                  bottom: _selected != null ? box.maxHeight * pointSheetSize : timelineHeight,
                ),
                initialCamera: prefs.camera,
                onCreated: (c) => _canvas = c,
                onTapPoint: _openPoint,
                onTapFeature: _openFeature,
                onTapWeather: _openWeather,
                onTapMap: (p) => setState(() => _probe = _shownGrid == null ? null : p),
                onCameraIdle: (c) => _prefs.change((p) => p.copyWith(camera: c)),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Pending.mapChipRow),
                  // 7 chip: dựng hết một lần (Row), không cần danh sách lười.
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen, vertical: AppSpace.xs),
                    child: Row(
                      children: [
                        for (final (i, h) in hazardChoices(index).indexed) ...[
                          if (i > 0) const SizedBox(width: AppSpace.gap),
                          AppChip(
                            label: h.label,
                            floating: true,
                            selected: !offline && h.key == prefs.layer,
                            onPressed: () => _onChip(h.key, index, offline),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // Vị trí của tôi trong vùng 300 m của điểm Cao, Rất cao (mục 19).
                if (danger?.near != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.gap, AppSpace.screen, 0),
                    // Nổi trên bản đồ: chữ to giới hạn 1,3 lần như thanh thời gian, không che hết cột nút.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: AppSize.barTextScaleMax,
                      child: DangerStrip(floating: true, onView: (p) => _focus(PointHit(p))),
                    ),
                  ),
                if (banner != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.gap, AppSpace.screen, 0),
                    child: banner,
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, AppSpace.gap, AppSpace.screen, 0),
                  child: Column(
                    children: [
                      for (final (i, b) in <(IconData, String, VoidCallback)>[
                        (LucideIcons.layers, 'Lớp bản đồ', () => _openLayers(offline)),
                        (
                          LucideIcons.list,
                          'Chú giải',
                          () => _openLegend(
                            layer,
                            // Lớp chưa có đối tượng (lũ quét hiện nay) không cần chú giải.
                            {
                              for (final k in shown)
                                if (!(mapIndex.value?.data.layer(k)?.empty ?? false)) k,
                            },
                            overlayLayers,
                            user != null,
                            severeFlood.isNotEmpty,
                          ),
                        ),
                        (LucideIcons.locateFixed, 'Vị trí của tôi', _locate),
                        (LucideIcons.fullscreen, 'Xem toàn xã', () => _canvas?.showExtent()),
                      ].indexed) ...[
                        if (i > 0) const SizedBox(height: Pending.mapButtonGap),
                        AppButton(icon: b.$1, semanticLabel: b.$2, variant: AppButtonVariant.map, onPressed: b.$3),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_shownGrid != null && _probe != null && fi >= 0)
            Positioned(
              left: AppSpace.screen,
              right: AppSpace.screen,
              bottom: timelineHeight + AppSpace.gap,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: AppSize.barTextScaleMax,
                child: _ProbeCard(
                  layer: layer!,
                  value: cellValue(
                    _shownGrid!.values,
                    _keep('cell', (_probe, _shownGrid!.grid), () => _shownGrid!.grid.cellAt(_probe!)),
                    layer,
                  ),
                  time: frameLabel(layer.period, frames[fi].time, index!.now ?? ref.read(clockProvider)()),
                  place: _placeOf(_probe!),
                  onClose: () => setState(() => _probe = null),
                ),
              ),
            ),
          if (fi >= 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: AppSize.barTextScaleMax,
                child: TimelineBar(
                  layer: layer!,
                  frames: frames,
                  index: fi,
                  // "hôm nay", "ngày mai" theo giờ máy chủ: đồng hồ máy sai thì nhãn vẫn khớp mốc.
                  today: index!.now ?? ref.read(clockProvider)(),
                  expanded: _expanded,
                  playing: _play != null,
                  speed: _speed,
                  status: status,
                  onSelect: (i) => setState(() {
                    _stop();
                    _viewTime = frames[i].time;
                  }),
                  onPlay: _togglePlay,
                  onSpeed: (s) => setState(() {
                    _speed = s;
                    if (_play != null) _startTimer();
                  }),
                  onToggle: () => setState(() => _expanded = !_expanded),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Tên thôn chứa [p] (lớp xom, kể cả khi đang tắt lớp); ngoài các thôn thì "Ngoài xã" nếu ngoài ranh giới xã.
  String? _placeOf(LatLon p) {
    final xom = ref.read(layerGeojsonProvider('xom')).value?.data;
    final name = xom == null ? null : hamletNameAt(xom, p);
    if (name != null) return 'Thôn $name';
    final border = ref.read(layerGeojsonProvider('ranh-gioi')).value?.data;
    return border != null && featureAt(border, p) == null ? 'Ngoài xã' : null;
  }

  /// Chip chỉ có khi đã có danh sách lớp dự báo ([hazardChoices]).
  void _onChip(String key, ForecastIndex? index, bool offline) {
    final message = offline
        ? 'Không có mạng. Lớp dự báo tạm ẩn.'
        : index?.gridVersion == null
        ? 'Lớp dự báo đang được chuẩn bị.'
        : null;
    if (message != null) return showAppSnackBar(context, message);
    _toggleLayer(key);
  }

  void _openLayers(bool offline) => showMapSheet<void>(
    context,
    dim: true,
    builder: (_) => LayerSheet(
      viewTime: _timeline == null ? (_viewTime ?? ref.read(clockProvider)()) : _timeline!.frames[_timeline!.index].time,
      offline: offline,
      onLayer: _toggleLayer,
    ),
  );

  void _openLegend(ForecastLayer? layer, Set<String> shown, List<MapLayer> overlays, bool showsUser, bool floodAlert) =>
      showMapSheet<void>(
        context,
        builder: (_) =>
            LegendSheet(layer: layer, shown: shown, overlays: overlays, showsUser: showsUser, floodAlert: floodAlert),
      );
}

/// Giá trị ô lưới tại chỗ chạm: tên lớp, mức (lớp thiên tai) hoặc số kèm đơn vị (lớp đầu vào), giờ đang xem, thôn.
class _ProbeCard extends StatelessWidget {
  const _ProbeCard({
    required this.layer,
    required this.value,
    required this.time,
    required this.place,
    required this.onClose,
  });

  final ForecastLayer layer;
  final double? value;
  final String time;
  final String? place;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final v = value;
    final input = inputLayers.any((l) => l.key == layer.key);
    final level = layer.levelOf(v);
    final text = v == null
        ? 'Không có số liệu tại đây'
        : input
        ? '${fmtNum(v)} ${layer.unit}'
        : (level?.label ?? 'Dưới ngưỡng');
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.card, AppSpace.gap, AppSpace.xs, AppSpace.gap),
        decoration: BoxDecoration(
          color: AppColors.base100,
          borderRadius: BorderRadius.circular(AppRadius.control),
          boxShadow: AppShadow.soft,
        ),
        child: Row(
          children: [
            if (!input && level != null) ...[
              Container(
                width: AppSize.chipIcon,
                height: AppSize.chipIcon,
                decoration: BoxDecoration(color: level.color, borderRadius: BorderRadius.circular(AppSpace.xs)),
              ),
              const SizedBox(width: AppSpace.gap),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${layerName(layer)}: $text', style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
                  Text([time, ?place].join(' · '), style: AppText.bodySm.copyWith(color: AppColors.ink2)),
                ],
              ),
            ),
            AppButton(
              icon: LucideIcons.x,
              semanticLabel: 'Đóng giá trị ô',
              variant: AppButtonVariant.text,
              onPressed: onClose,
            ),
          ],
        ),
      ),
    );
  }
}

/// Dải báo nền cap-1-soft nổi dưới dải chip (mất mạng, thiếu khoá, lỗi tải lớp).
class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: CapLevel.c1.soft,
        borderRadius: BorderRadius.circular(AppRadius.control),
        boxShadow: AppShadow.soft,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: AppSize.iconInButton, color: CapLevel.c1.ink),
          ),
          const SizedBox(width: AppSpace.gap),
          Expanded(
            child: Text(
              text,
              style: AppText.bodySm.copyWith(color: CapLevel.c1.ink, fontWeight: FontWeight.w500),
            ),
          ),
          ?action,
        ],
      ),
    ),
  );
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Text(
          'Chưa tải được lớp dự báo.',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.bodySm.copyWith(color: AppColors.ink2),
        ),
      ),
      AppButton(label: 'Thử lại', variant: AppButtonVariant.text, size: AppButtonSize.small, onPressed: onPressed),
    ],
  );
}
