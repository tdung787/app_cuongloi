// Bộ công cụ cho đợt kiểm thử trên máy ảo (integration_test/review_*_test.dart).
// Không phải mã của app: chỉ dùng khi chạy `flutter test integration_test/...` có tool/review/shot_server.py.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pcttcuongloi/app.dart';
import 'package:pcttcuongloi/core/data/providers.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/network/http_json_api.dart';
import 'package:pcttcuongloi/core/network/json_api.dart';
import 'package:pcttcuongloi/core/widgets/app_tab_bar.dart';
import 'package:pcttcuongloi/features/onboarding/presentation/onboarding_page.dart';
import 'package:pcttcuongloi/features/permissions/permission_page.dart' show rootNavigatorKey;

/// Nối tới tool/review/shot_server.py qua `adb reverse tcp:8765 tcp:8765`.
class Host {
  Host._(this._socket, this._lines);

  final Socket _socket;
  final StreamIterator<String> _lines;

  static Future<Host> connect() async {
    final s = await Socket.connect('127.0.0.1', 8765, timeout: const Duration(seconds: 10));
    return Host._(s, StreamIterator(utf8.decoder.bind(s).transform(const LineSplitter())));
  }

  Future<String> send(String cmd) async {
    _socket.write('$cmd\n');
    await _socket.flush();
    return await _lines.moveNext() ? _lines.current : 'closed';
  }

  Future<void> close() => _socket.close();
}

/// Lớp chen giữa app và nguồn dữ liệu: giả mất mạng cho cả phần dữ liệu giả (đọc từ tệp trong app,
/// không qua mạng), và thay danh sách bản tin để dựng tình huống cấp 2, cấp 3, không có cảnh báo.
class ScenarioApi implements JsonApi {
  ScenarioApi(this.inner);

  final JsonApi inner;
  bool offline = false;

  /// null: bản tin như dữ liệu thường.
  List<Map<String, Object?>>? warnings;

  @override
  Future<Object?> get(String path, {Map<String, String>? query, bool interactive = false}) async {
    if (offline) throw const ApiException(ApiErrorKind.offline);
    final res = await inner.get(path, query: query, interactive: interactive);
    final w = warnings;
    if (w != null && res is Map) {
      if (path == '/api/canh-bao') return <String, Object?>{...res, 'items': w};
      if (path == '/api/trang-chu') {
        return <String, Object?>{...res, 'canh_bao': w.where((e) => e['trang_thai'] == 'dang_hieu_luc').toList()};
      }
    }
    return res;
  }

  @override
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers, Duration? timeout}) {
    if (offline) throw const ApiException(ApiErrorKind.offline);
    return inner.post(path, data: data, headers: headers, timeout: timeout);
  }
}

/// Bản tin dạng máy chủ, hiệu lực quanh giờ hiện tại.
Map<String, Object?> warningJson({required int id, required int cap, String kind = 'sat_lo', String title = ''}) {
  final now = DateTime.now();
  String iso(DateTime t) => '${t.toIso8601String().split('.').first}+07:00';
  return {
    'id': id,
    'loai': kind,
    'loai_nhan': '',
    'cap': cap,
    'cap_nhan': '',
    'mau': '#000000',
    'tieu_de': title.isEmpty ? 'Cảnh báo nguy cơ sạt lở đất trên địa bàn xã Cường Lợi' : title,
    'noi_dung': 'Mưa lớn kéo dài, đất đã bão hoà nước. Nguy cơ sạt lở đất ở các sườn đồi dốc, taluy đường.',
    'khuyen_cao': 'Rời khỏi nhà sát taluy, sườn dốc\nKhông đi qua ngầm, tràn khi nước chảy xiết\nTheo dõi loa của xã\nChuẩn bị đèn pin, áo mưa',
    'khu_vuc': <String>[],
    'hieu_luc_tu': iso(now.subtract(const Duration(hours: 2))),
    'hieu_luc_den': iso(now.add(const Duration(hours: 10))),
    'phat_luc': iso(now.subtract(const Duration(hours: 2, minutes: 15))),
    'thu_hoi_luc': null,
    'nguon': 'UBND xã Cường Lợi',
    'trang_thai': 'dang_hieu_luc',
    'trang_thai_nhan': '',
  };
}

class Review {
  Review(this.tester, this.host, {required this.prefix});

  final WidgetTester tester;

  /// null khi chỉ đo độ mượt (không chụp, không điều khiển máy ảo).
  final Host? host;

  /// Tiền tố tên ảnh: '' cho bản thử nghiệm, 'that_' cho bản thật.
  final String prefix;
  late ScenarioApi api;
  final results = <String>[];

  /// Lỗi app chưa bắt (ngoài các bước): ghi lại cho báo cáo thay vì dừng cả lượt chạy.
  final appErrors = <String>[];
  FlutterExceptionHandler? _testOnError;

  void _appError(Object e) {
    final line = e.toString().split('\n').take(3).join(' ');
    appErrors.add(line);
    debugPrint('REVIEW LỖI APP: $e');
  }

  /// Gọi ở cuối test: trả lại bộ bắt lỗi của flutter_test.
  void restoreErrorHandler() {
    if (_testOnError != null) FlutterError.onError = _testOnError;
  }

  ProviderContainer get container => ProviderScope.containerOf(tester.element(find.byType(App)));

  /// Mở app như main(): đọc thư mục dữ liệu trên máy, biết có phải lần mở đầu không.
  Future<void> launch() async {
    final dir = await getApplicationSupportDirectory();
    final firstRun = await isFirstRun(UserStore(Directory('${dir.path}/user')));
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _testOnError ??= FlutterError.onError;
    FlutterError.onError = (d) {
      // Kèm widget gây lỗi (dòng "The relevant error-causing widget was").
      final text = d.toString().split('\n');
      final i = text.indexWhere((l) => l.contains('relevant error-causing widget'));
      _appError('${d.exception}${i < 0 ? '' : ' | ${text.skip(i + 1).take(2).map((l) => l.trim()).join(' ')}'}');
    };
    runZonedGuarded(
      () => runApp(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            appDirProvider.overrideWithValue(dir),
            firstRunProvider.overrideWithValue(firstRun),
            jsonApiProvider.overrideWith(
              (ref) => api = ScenarioApi(buildJsonApi(HttpJsonApi(log: ref.watch(errorLogProvider)))),
            ),
          ],
          retry: (_, _) => null,
          child: const App(),
        ),
      ),
      (e, _) => _appError(e),
    );
    await settle(3000);
  }

  /// Chờ theo giờ thật: app có hoạt ảnh lặp (đang tải, bản đồ) nên không dùng pumpAndSettle.
  Future<void> settle([int ms = 1200]) async {
    for (var t = 0; t < ms; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  static bool found(Finder f) {
    try {
      return f.evaluate().isNotEmpty;
    } on StateError {
      return false; // .first/.last của tập rỗng
    }
  }

  Future<bool> waitFor(Finder f, {int ms = 15000}) async {
    for (var t = 0; t < ms; t += 200) {
      if (found(f)) return true;
      await tester.pump(const Duration(milliseconds: 200));
    }
    return false;
  }

  Future<void> shot(String name) async {
    await settle(600);
    final r = await host!.send('shot $prefix$name');
    if (r != 'ok') throw StateError('chụp $name: $r');
  }

  Future<void> cmd(String c) async {
    final r = await host!.send(c);
    if (r != 'ok') throw StateError('$c: $r');
  }

  Future<void> go(String path) async {
    GoRouter.of(tester.element(find.byType(Navigator).first)).go(path);
    await settle(1500);
  }

  Future<void> tap(Finder f, {int wait = 1200}) async {
    if (!await waitFor(f, ms: 8000)) {
      await scrollTo(f); // có thể đang nằm ngoài màn hình
      if (!found(f)) throw StateError('không thấy $f');
    }
    await tester.ensureVisible(f.first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(f.first, warnIfMissed: false);
    await settle(wait);
  }

  Future<void> tapText(String text, {int wait = 1200}) => tap(find.text(text).hitTestable(), wait: wait);

  Future<void> tapLabel(Pattern label, {int wait = 1200}) =>
      tap(find.bySemanticsLabel(label).hitTestable(), wait: wait);

  Future<void> tab(String label) async {
    await tap(find.descendant(of: find.byType(AppTabBar), matching: find.text(label)), wait: 2500);
  }

  /// Kéo danh sách dọc đang hiện tới khi thấy [f] (không dùng .hitTestable() trong [f]).
  /// Về đầu danh sách trước rồi kéo xuống, nên tìm được cả thứ nằm phía trên.
  Future<void> scrollTo(Finder f, {double step = 350, int max = 30}) async {
    bool visible() => found(f.hitTestable());
    if (visible()) return;
    if (found(f)) {
      await tester.ensureVisible(f.first);
      await settle(500);
      if (visible()) return;
    }
    await drag(3000);
    await drag(3000);
    for (var i = 0; i < max && !visible(); i++) {
      if (found(f)) {
        await tester.ensureVisible(f.first);
        await settle(500);
        if (visible()) break;
      }
      await drag(-step);
    }
  }

  Future<void> drag(double dy) async {
    final lists = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
    await tester.dragFrom(tester.getCenter(lists.last), Offset(0, dy));
    await settle(600);
  }

  Future<void> enter(Finder field, String text) async {
    if (!await waitFor(field)) throw StateError('không thấy ô nhập $field');
    await tester.ensureVisible(field.first);
    for (var attempt = 0; attempt < 3; attempt++) {
      await tester.showKeyboard(field.first);
      await settle(600); // chờ ô nối với bàn phím rồi mới gõ
      tester.testTextInput.enterText(text);
      await settle(800);
      final shown = tester.widget<EditableText>(find.descendant(of: field.first, matching: find.byType(EditableText)));
      if (shown.controller.text == text) return;
    }
    throw StateError('không gõ được chữ vào $field');
  }

  Future<void> hideKeyboard() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(600);
  }

  /// Một bước kiểm thử: lỗi thì chụp lại màn đang hiện, ghi lại và làm bước sau.
  Future<void> step(String name, Future<void> Function() body) async {
    debugPrint('REVIEW >>> $name');
    try {
      await body();
      results.add('ĐẠT  $name');
    } catch (e, s) {
      final msg = e.toString().split('\n').first;
      results.add('LỖI  $name: $msg');
      debugPrint('REVIEW LỖI $name: $e\n$s');
      try {
        await host?.send('shot ${prefix}loi_${name.replaceAll(RegExp(r'[^a-z0-9_]'), '_')}');
      } catch (_) {}
      // Đóng hộp thoại, bảng trượt còn mở để bước sau bắt đầu sạch (không bấm Back của máy: ở màn gốc sẽ thoát app).
      try {
        rootNavigatorKey.currentState?.popUntil((r) => r.isFirst);
        await settle(800);
      } catch (_) {}
    }
    await host?.send('log ${results.last}');
  }
}
