import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcttcuongloi/core/cache/json_cache.dart';
import 'package:pcttcuongloi/core/data/cached_loader.dart';
import 'package:pcttcuongloi/core/data/providers.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/network/error_log.dart';
import 'package:pcttcuongloi/core/network/fixture_json_api.dart';
import 'package:pcttcuongloi/core/network/http_json_api.dart';
import 'package:pcttcuongloi/core/network/json_api.dart';
import 'package:pcttcuongloi/core/theme/tokens.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/core/utils/text.dart';
import 'package:pcttcuongloi/core/utils/uuid.dart';
import 'package:pcttcuongloi/features/reports/data/report_photos.dart';
import 'package:pcttcuongloi/features/catalog/domain/catalog.dart';
import 'package:pcttcuongloi/features/home/domain/home_data.dart';
import 'package:pcttcuongloi/features/media/domain/media.dart';
import 'package:pcttcuongloi/features/news/domain/news.dart';
import 'package:pcttcuongloi/features/reports/data/report_repository.dart';
import 'package:pcttcuongloi/features/reports/domain/report.dart';
import 'package:pcttcuongloi/features/warnings/data/warning_repository.dart';
import 'package:pcttcuongloi/features/warnings/domain/warning.dart';

import '../tool/gen_fixtures.dart';
import 'support/fakes.dart';

const _offline = ApiException(ApiErrorKind.offline);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CachedLoader', () {
    late FakeApi api;
    late MemoryCache cache;
    late DateTime now;
    late CachedLoader loader;
    final old = DateTime(2026, 12, 8, 13, 7);

    setUp(() {
      api = FakeApi()..response = 'mới';
      cache = MemoryCache();
      now = old.add(const Duration(minutes: 1));
      loader = CachedLoader(api: api, cache: cache, dropSamples: true, now: () => now);
    });

    Future<List<Cached<String>>> load({String? version, bool force = false}) => loader
        .load(
          '/x',
          parse: (j) => j! as String,
          ttl: version == null ? const Duration(minutes: 2) : null,
          version: version,
          force: force,
        )
        .toList();

    String show(List<Cached<String>> r) => r.map((c) => '${c.data}${c.offline ? '(offline)' : ''}').join(',');

    test('bản lưu còn hạn: không gọi mạng', () async {
      await cache.write('/x', 'cũ', savedAt: old);
      expect(show(await load()), 'cũ');
      expect(api.calls, 0);
    });

    test('hết hạn: hiện bản lưu ngay rồi bản mới, và lưu bản mới', () async {
      await cache.write('/x', 'cũ', savedAt: old);
      now = old.add(const Duration(minutes: 3));
      expect(show(await load()), 'cũ,mới');
      expect(cache.entries['/x']!.body, 'mới');
    });

    test('đồng hồ máy lùi giờ: coi như hết hạn', () async {
      await cache.write('/x', 'cũ', savedAt: old);
      now = old.subtract(const Duration(days: 1));
      expect(show(await load()), 'cũ,mới');
    });

    test('mất mạng có bản lưu: hiện bản lưu kèm giờ, đánh dấu offline', () async {
      await cache.write('/x', 'cũ', savedAt: old);
      now = old.add(const Duration(hours: 1));
      api.error = _offline;
      final r = await load();
      expect(show(r), 'cũ,cũ(offline)');
      expect(r.last.savedAt, old);
    });

    test('mất mạng chưa có gì: báo lỗi', () async {
      api.error = _offline;
      expect(load(), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.offline)));
    });

    test('kéo để tải lại: bỏ qua hạn, gọi mạng ngay', () async {
      await cache.write('/x', 'cũ', savedAt: old);
      expect(show(await load(force: true)), 'mới');
    });

    test('theo version: cùng version không gọi mạng, khác version thì tải', () async {
      await cache.write('/x', 'cũ', version: 'v1', savedAt: old.subtract(const Duration(days: 30)));
      expect(show(await load(version: 'v1')), 'cũ');
      expect(show(await load(version: 'v2')), 'cũ,mới');
      expect(cache.entries['/x']!.version, 'v2');
    });

    test('404 không coi là mất mạng', () async {
      await cache.write('/x', 'cũ', savedAt: old.subtract(const Duration(hours: 1)));
      api.error = const ApiException(ApiErrorKind.notFound);
      expect(load(), throwsA(isA<ApiException>()));
    });

    test('người dùng đang chờ (tra mã) gặp 429: báo lỗi, không hiện bản cũ', () async {
      await cache.write('/x', 'cũ', savedAt: old.subtract(const Duration(hours: 1)));
      api.error = const ApiException(ApiErrorKind.rateLimited);
      final r = loader.load('/x', parse: (j) => j! as String, ttl: const Duration(minutes: 2), interactive: true);
      expect(r.toList(), throwsA(isA<ApiException>()));
    });

    test('dữ liệu sai: ghi nhật ký, giữ bản lưu', () async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final log = File('${dir.path}/errors.log');
      loader = CachedLoader(api: api, cache: cache, log: ErrorLog(log), dropSamples: true, now: () => now);
      await cache.write('/x', 'cũ', savedAt: old.subtract(const Duration(hours: 1)));
      api.response = 42; // không phải chuỗi
      expect(show(await load()), 'cũ,cũ(offline)');
      expect(log.readAsStringSync(), contains('dữ liệu sai /x'));
    });
  });

  test('JsonCache: hai lần ghi cùng khoá chạy song song không lỗi, đọc ra một trong hai bản', () async {
    final dir = Directory.systemTemp.createTempSync('cache_song_song');
    addTearDown(() => dir.deleteSync(recursive: true));
    final cache = JsonCache(dir);
    await Future.wait([
      for (var i = 0; i < 8; i++) cache.write('/api/ban-do/lop', {'lan': i}),
    ]);
    expect(((await cache.read('/api/ban-do/lop'))!.body! as Map)['lan'], isA<int>());
    expect(dir.listSync().where((f) => f.path.endsWith('.tmp')), isEmpty, reason: 'không để sót tệp tạm');
  });

  test('JsonCache ghi đọc tệp thật; tệp hỏng coi như chưa lưu', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final cache = JsonCache(dir);
    await cache.write('/api/tin-tuc?chuyen-muc=du-bao', {'a': 'Sạt lở'}, version: 'v1');
    final e = (await cache.read('/api/tin-tuc?chuyen-muc=du-bao'))!;
    expect(e.body, {'a': 'Sạt lở'});
    expect(e.version, 'v1');

    final file = dir.listSync().whereType<File>().single;
    file.writeAsStringSync('{hỏng');
    expect(await cache.read('/api/tin-tuc?chuyen-muc=du-bao'), isNull);
    expect(file.existsSync(), isFalse);
  });

  test('Dọn bộ nhớ đệm không xoá dữ liệu người dùng', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final container = ProviderContainer(overrides: [appDirProvider.overrideWithValue(dir)]);
    addTearDown(container.dispose);
    final cache = container.read(jsonCacheProvider);
    final user = container.read(userStoreProvider);
    await cache.write('/api/canh-bao', {'items': []});
    await user.write(UserKey.myReports, ['K7P2QX9M']);
    await user.write(UserKey.hamlet, 2);

    await cache.clear();
    expect(await cache.read('/api/canh-bao'), isNull);
    expect(await user.read(UserKey.myReports), ['K7P2QX9M']);
    expect(await user.read(UserKey.hamlet), 2);
  });

  test('Nhật ký lỗi không quá 500 KB, xoá dòng cũ nhất', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/errors.log');
    final line = '${'x' * 99}\n';
    file.writeAsStringSync('dòng đầu\n${line * 5200}'); // khoảng 520 KB
    await ErrorLog(file).add('503 /api/thoi-tiet');
    final text = file.readAsStringSync();
    expect(file.lengthSync(), lessThanOrEqualTo(ErrorLog.maxBytes));
    expect(text, isNot(contains('dòng đầu')));
    expect(text.startsWith('x'), isTrue); // cắt ở đầu dòng
    expect(text.trimRight().endsWith('503 /api/thoi-tiet'), isTrue);
  });

  test('UUID v4 đúng dạng, mỗi lần một khác', () {
    final re = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
    final ids = {for (var i = 0; i < 100; i++) uuidV4()};
    expect(ids.length, 100);
    expect(ids.every(re.hasMatch), isTrue);
  });

  group('Dữ liệu giả chỉ ở bản thử nghiệm (DU_LIEU_GIA)', () {
    test('bản không cờ gọi thẳng máy chủ, bản thử nghiệm mới dùng dữ liệu giả', () {
      final http = HttpJsonApi();
      expect(buildJsonApi(http, demo: false), same(http));
      expect(buildJsonApi(http, demo: true), isA<RoutedJsonApi>());
      expect(buildJsonApi(http), same(http), reason: 'test chạy không kèm --dart-define=DU_LIEU_GIA');
    });

    test('assets/fixtures/ không khai báo là asset (không vào bản build)', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, isNot(contains('assets/fixtures')));
    });

    test('dữ liệu giả chỉ được dùng qua buildJsonApi, sau hằng số DU_LIEU_GIA', () {
      final users = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        final text = f.readAsStringSync();
        if (text.contains('FixtureJsonApi(') || text.contains('fixtures.g.dart')) users.add(f.path);
      }
      expect(users.toSet(), {'lib/core/data/providers.dart', 'lib/core/network/fixture_json_api.dart'});
      final providers = File('lib/core/data/providers.dart').readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
      expect(providers, contains("const demoBuild = bool.fromEnvironment('DU_LIEU_GIA');"));
      expect(providers, contains('bool demo = demoBuild}) => demo ? RoutedJsonApi(http, FixtureJsonApi()) : http;'));
    });

    test('fixtures.g.dart khớp assets/fixtures/ (chạy dart run tool/gen_fixtures.dart nếu lệch)', () {
      expect(File(outputPath).readAsStringSync(), generateFixtures());
    });
  });

  group('HttpJsonApi', () {
    late _Adapter adapter;
    late HttpJsonApi api;
    late Directory dir;

    setUp(() {
      adapter = _Adapter();
      dir = Directory.systemTemp.createTempSync();
      api = HttpJsonApi(
        dio: Dio(BaseOptions(baseUrl: 'https://example.test'))..httpClientAdapter = adapter,
        log: ErrorLog(File('${dir.path}/errors.log')),
        maxRetryWait: Duration.zero,
      );
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('429: đợi Retry-After rồi tự thử lại', () async {
      adapter.replies = [(429, '{}'), (429, '{}'), (200, '{"ok":true}')];
      expect(await api.get('/api/thoi-tiet'), {'ok': true});
      expect(adapter.calls, 3);
    });

    test('người dùng đang chờ (tra mã, gửi form) gặp 429: báo lỗi ngay, không đợi', () async {
      adapter.replies = [(429, '{}')];
      await expectLater(
        api.get('/api/phan-anh/K7P2QX9M', interactive: true),
        throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.rateLimited)),
      );
      adapter.replies = [(429, '{}')];
      await expectLater(api.post('/api/phan-anh'), throwsA(isA<ApiException>()));
      expect(adapter.calls, 2);
    });

    test('gửi kèm header Idempotency-Key', () async {
      adapter.replies = [(201, '{"ma":"K7P2QX9M"}')];
      expect((await submitReport(api, idempotencyKey: 'k-1', data: {})).code, 'K7P2QX9M');
      expect(adapter.lastHeaders['idempotency-key'], 'k-1');
    });

    test('vẫn 429 sau 2 lần thử: rateLimited', () async {
      adapter.replies = [(429, '{}'), (429, '{}'), (429, '{}')];
      expect(api.get('/a'), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.rateLimited)));
    });

    test('5xx: lỗi máy chủ, có ghi nhật ký', () async {
      adapter.replies = [(503, 'Bảo trì')];
      await expectLater(api.get('/a'), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.server)));
      expect(File('${dir.path}/errors.log').readAsStringSync(), contains('503 /a'));
    });

    test('422: lý do của máy chủ', () async {
      adapter.replies = [(422, '{"message":"Mô tả quá ngắn."}')];
      expect(
        api.post('/api/phan-anh'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Mô tả quá ngắn.')),
      );
    });

    test('không kết nối được: offline', () async {
      adapter.fail = true;
      expect(api.get('/a'), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.offline)));
    });
  });

  group('Dữ liệu giả', () {
    final api = FixtureJsonApi();
    Future<Json> get(String path, [Map<String, String>? q]) async => (await api.get(path, query: q))! as Json;

    test('mọi tệp đọc được thành mô hình', () async {
      Catalog.fromJson(await get('/api/danh-muc'));
      HomeData.fromJson(await get('/api/trang-chu'));
      WarningFeed.fromJson(await get('/api/canh-bao'));
      NewsPage.fromJson(await get('/api/tin-tuc'));
      NewsArticle.fromJson(await get('/api/tin-tuc/ban-tin-du-bao-thoi-tiet-3-ngay-toi'));
      ReportLookup.fromJson(await get('/api/phan-anh/K7P2QX9M'), code: 'K7P2QX9M');
      final albums = parseList((await get('/api/thu-vien-anh'))['items'], Album.fromJson);
      final album = AlbumDetail.fromJson(await get('/api/thu-vien-anh/${albums.first.slug}'));
      expect(album.photos.length, album.album.count);
      parseList((await get('/api/video'))['items'], Video.fromJson);
    });

    test('mọi trường dữ liệu giả trả về đều có trong docs/api-may-chu.md hoặc docs/doi-chieu-api.md', () async {
      final keys = <String>{};
      void walk(Object? o) {
        if (o is Map) {
          for (final e in o.entries) {
            if (e.key != serverDateKey) keys.add(e.key as String); // khoá app tự gắn (header Date)
            walk(e.value);
          }
        } else if (o is List) {
          o.forEach(walk);
        }
      }

      for (final path in [
        '/api/danh-muc',
        '/api/trang-chu',
        '/api/canh-bao',
        '/api/tin-tuc',
        '/api/tin-tuc/ban-tin-du-bao-thoi-tiet-3-ngay-toi',
        '/api/thu-vien-anh',
        '/api/thu-vien-anh/dien-tap-ung-pho-sat-lo-khu-vuc-4',
        '/api/video',
        '/api/phan-anh/K7P2QX9M',
      ]) {
        walk(await api.get(path));
      }
      walk(await api.post('/api/phan-anh', headers: {'Idempotency-Key': 'k'}));
      walk(await api.post('/api/tro-ly/hoi', data: {'cau_hoi': 'Đêm nay có rét không?', 'lich_su': <Object>[]}));

      final docs = File('docs/api-may-chu.md').readAsStringSync() + File('docs/doi-chieu-api.md').readAsStringSync();
      final missing = keys.where((k) => !RegExp('\\b${RegExp.escape(k)}\\b').hasMatch(docs));
      expect(missing, isEmpty, reason: 'có trong dữ liệu giả, thiếu trong tài liệu');
    });

    test('tin: 12 tin mỗi trang, lọc chuyên mục, tìm theo tiêu đề và tóm tắt (phân biệt dấu như máy chủ)', () async {
      final first = await get('/api/tin-tuc');
      final (p1, p1Total) = (NewsPage.fromJson(first), first['tong']! as int);
      expect((p1.items.length, p1.hasMore), (12, true));
      final p2 = NewsPage.fromJson(await get('/api/tin-tuc', {'trang': '2'}));
      expect((p2.items.length, p2.hasMore), (p1Total - 12, false));

      final guide = NewsPage.fromJson(await get('/api/tin-tuc', {'chuyen-muc': 'huong-dan'}));
      expect(guide.items.every((n) => n.category?.key == 'huong-dan'), isTrue);

      final found = NewsPage.fromJson(await get('/api/tin-tuc', {'q': 'sạt lở'}));
      expect(found.items, isNotEmpty);
      // Khớp tiêu đề hoặc tóm tắt: đủ 3 tin có "sạt lở" trong tiêu đề.
      expect(found.items.where((n) => n.title.toLowerCase().contains('sạt lở')).length, 3);
      expect(NewsPage.fromJson(await get('/api/tin-tuc', {'q': 'sat lo'})).items, isEmpty);
    });

    test('trang chủ chỉ có bản tin đang hiệu lực', () async {
      final home = HomeData.fromJson(await get('/api/trang-chu'));
      expect(home.warnings.map((w) => w.status).toSet(), {WarningStatus.active});
    });

    test('phản ánh: mã chữ thường vẫn tra được, mã sai là 404', () async {
      expect(ReportLookup.fromJson(await get('/api/phan-anh/k7p2qx9m'), code: 'k7p2qx9m').status, ReportStatus.done);
      expect(get('/api/phan-anh/AAAAAAAA'), throwsA(isA<ApiException>()));
    });

    test('gửi phản ánh: mã 8 ký tự; gửi lại cùng Idempotency-Key thì trả mã cũ', () async {
      final code = (await submitReport(api, idempotencyKey: 'k-1', data: {})).code;
      expect(code, matches(RegExp(r'^[A-HJKMNP-Z2-9]{8}$')));
      expect((await submitReport(api, idempotencyKey: 'k-1', data: {})).code, code);
      expect(api.post('/api/phan-anh'), throwsA(isA<ApiException>())); // thiếu khoá
      // Có trường `website` (ô bẫy chặn bot) thì máy chủ từ chối.
      expect(
        api.post('/api/phan-anh', data: {'website': 'x'}, headers: {'Idempotency-Key': 'k-2'}),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 422)),
      );
    });
  });

  test('Bản tin: khuyến cáo nhiều dòng thành từng bước', () async {
    final w = WarningFeed.fromJson((await FixtureJsonApi().get('/api/canh-bao'))! as Json).items.first;
    expect(w.adviceSteps.length, 4);
    expect(w.level, CapLevel.c2);
  });

  group('Dữ liệu giả theo ngày chạy', () {
    for (final now in [
      DateTime.utc(2026, 12, 10, 7, 15), // đúng ngày của tệp mẫu, 14:15 giờ VN: không dời
      DateTime.utc(2027, 3, 4, 17, 30), // 00:30 giờ VN
      DateTime.utc(2027, 3, 4, 1), // 08:00
      DateTime.utc(2027, 3, 4, 16, 59), // 23:59
    ]) {
      test('lúc $now: bản đang hiệu lực bao quanh giờ chạy, bản chưa hiệu lực từ ngày mai, giờ phát đã qua', () async {
        final feed = WarningFeed.fromJson((await FixtureJsonApi(now: () => now).get('/api/canh-bao'))! as Json);
        final byStatus = <WarningStatus, List<Warning>>{};
        for (final w in feed.items) {
          (byStatus[w.status] ??= []).add(w);
          expect(w.issuedAt!.isAfter(now), isFalse, reason: 'bản ${w.id} phát lúc ${w.issuedAt}');
        }
        final today = now.toUtc().add(const Duration(hours: 7));
        final tomorrow = DateTime.utc(today.year, today.month, today.day + 1).subtract(const Duration(hours: 7));
        for (final w in byStatus[WarningStatus.active]!) {
          expect(w.validFrom!.isBefore(now) && w.validTo!.isAfter(now), isTrue, reason: 'bản ${w.id}');
        }
        int dayOf(DateTime t) => t.toUtc().add(const Duration(hours: 7)).difference(DateTime.utc(2026)).inDays;
        expect(byStatus[WarningStatus.active]!.map((w) => dayOf(w.validTo!) - dayOf(now)).reduce(max), 5);
        expect(byStatus[WarningStatus.active]!.map((w) => dayOf(now) - dayOf(w.validFrom!)), everyElement(1));
        for (final w in byStatus[WarningStatus.upcoming]!) {
          expect(w.validFrom!.isBefore(tomorrow), isFalse, reason: 'bản ${w.id} bắt đầu từ ngày mai');
        }
        for (final w in byStatus[WarningStatus.expired]!) {
          expect(w.validTo!.isBefore(now), isTrue, reason: 'bản ${w.id}');
        }
      });
    }
  });

  test('foldVi bỏ dấu', () {
    expect(foldVi('Sạt Lở ĐẤT, Lũ quét'), 'sat lo dat, lu quet');
    expect(foldVi('Sạt lở'), 'sat lo'); // dấu rời
  });

  group('Riverpod', () {
    late FakeApi api;
    late ProviderContainer container;

    setUp(() {
      api = FakeApi();
      container = ProviderContainer(
        overrides: [
          cachedLoaderProvider.overrideWithValue(CachedLoader(api: api, cache: MemoryCache(), dropSamples: true)),
        ],
        retry: (_, _) => null,
      );
      addTearDown(container.dispose);
      container.listen(warningsProvider, (_, _) {}); // như màn hình đang mở
    });

    Json warning(int id, int cap, String status) => {
      'id': id,
      'loai': 'chung',
      'cap': cap,
      'tieu_de': 't',
      'noi_dung': 'n',
      'khuyen_cao': 'k',
      'khu_vuc': [],
      'hieu_luc_tu': '2026-12-08T18:00:00+07:00',
      'hieu_luc_den': '2026-12-18T18:00:00+07:00',
      'phat_luc': '2026-12-08T11:30:00+07:00',
      'nguon': 'UBND xã Cường Lợi',
      'trang_thai': status,
    };

    test('chấm đỏ tab Tin khi có bản tin cấp 2 đang hiệu lực; giữ thứ tự của máy chủ, bỏ bản chưa hiệu lực', () async {
      api.response = {
        'items': [
          warning(3, 2, 'dang_hieu_luc'),
          warning(1, 1, 'dang_hieu_luc'),
          warning(4, 3, 'chua_hieu_luc'),
          warning(2, 3, 'het_hieu_luc'),
        ],
      };
      await container.read(warningsProvider.future);
      expect(container.read(activeWarningsProvider).map((w) => w.id), [3, 1]);
      expect(container.read(newsTabDotProvider), isTrue);
    });

    test('kéo để tải lại khi mất mạng: giữ dữ liệu cũ, đánh dấu offline', () async {
      api.response = {
        'items': [warning(1, 1, 'dang_hieu_luc')],
      };
      await container.read(warningsProvider.future);
      expect(container.read(newsTabDotProvider), isFalse);
      api.error = _offline;
      await container.read(warningsProvider.notifier).refresh();
      final state = container.read(warningsProvider).value!;
      expect((state.offline, state.data.items.length), (true, 1));
    });

    test('kéo để tải lại khi chưa có gì: trạng thái lỗi', () async {
      api.error = _offline;
      await expectLater(container.read(warningsProvider.future), throwsA(isA<ApiException>()));
      await container.read(warningsProvider.notifier).refresh();
      expect(container.read(warningsProvider).hasError, isTrue);
    });
  });
  group('ảnh phản ánh trên máy', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('anh'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('chuyển ảnh tạm sang thư mục của phản ánh', () async {
      final photos = ReportPhotos(dir);
      final tmp = File('${dir.path}/${ReportPhotos.tempDir}/a.jpg')..createSync(recursive: true);
      final name = photos.finalName('k-1', '${ReportPhotos.tempDir}/a.jpg');
      expect(name, 'k-1/a.jpg');
      await photos.commit('${ReportPhotos.tempDir}/a.jpg', name);
      expect(tmp.existsSync(), isFalse);
      expect(await photos.exists(name), isTrue);
    });

    test('dọn ảnh tạm cũ hơn 1 ngày, giữ ảnh mới và ảnh đã chuyển', () async {
      final photos = ReportPhotos(dir);
      final now = DateTime(2026, 12, 11, 9);
      final old = File('${dir.path}/${ReportPhotos.tempDir}/cu.jpg')..createSync(recursive: true);
      old.setLastModifiedSync(now.subtract(const Duration(days: 1, minutes: 1)));
      final fresh = File('${dir.path}/${ReportPhotos.tempDir}/moi.jpg')..createSync();
      fresh.setLastModifiedSync(now.subtract(const Duration(hours: 23)));
      final kept = File('${dir.path}/k-1/anh.jpg')..createSync(recursive: true);
      kept.setLastModifiedSync(now.subtract(const Duration(days: 30)));
      await photos.sweepTemp(now: now);
      expect(old.existsSync(), isFalse);
      expect(fresh.existsSync(), isTrue);
      expect(kept.existsSync(), isTrue);
    });
  });
}

class _Adapter implements HttpClientAdapter {
  List<(int, String)> replies = [];
  bool fail = false;
  int calls = 0;
  Map<String, Object?> lastHeaders = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    lastHeaders = {for (final e in options.headers.entries) e.key.toLowerCase(): e.value};
    if (fail) throw const SocketException('Network is unreachable');
    final (status, body) = replies.removeAt(0);
    return ResponseBody.fromBytes(
      utf8.encode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [status == 503 ? 'text/plain' : Headers.jsonContentType],
        'retry-after': ['1'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
