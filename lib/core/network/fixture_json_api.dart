import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart' show FormData;

import '../utils/json.dart';
import '../utils/text.dart';
import 'fixtures.g.dart';
import 'json_api.dart';

/// Dữ liệu giả trong `assets/fixtures/`, cùng dạng với máy chủ (docs/api-may-chu.md), cho bản thử nghiệm
/// (DU_LIEU_GIA=true, xem [buildJsonApi]). Làm như máy chủ: lọc, tìm, chia trang, 404, Idempotency-Key,
/// gắn giờ "máy chủ" như header `Date` ([withServerDate]).
class FixtureJsonApi implements JsonApi {
  FixtureJsonApi({Random? random, DateTime Function()? now, this.mediaPerPage = 12})
    : _random = random ?? Random(),
      _now = now ?? DateTime.now;

  final Random _random;
  final DateTime Function() _now; // giờ của "máy chủ"

  /// Số album, video mỗi trang (máy chủ: 12).
  final int mediaPerPage;
  final _files = <String, Object?>{};
  final _submitted = <String, String>{}; // Idempotency-Key → mã phản ánh
  final _created = <String, Map<String, Object?>>{}; // mã → bản ghi của phản ánh vừa gửi

  /// Số phản ánh đã tạo (mỗi Idempotency-Key một phản ánh).
  int get createdCount => _submitted.length;

  static const _prefixes = [
    '/api/trang-chu',
    '/api/canh-bao',
    '/api/tin-tuc',
    '/api/thu-vien-anh',
    '/api/video',
    '/api/tro-ly/',
  ];
  static const _exact = ['/api/danh-muc', '/api/phan-anh'];

  static bool handles(String path) =>
      _exact.contains(path) || path.startsWith('/api/phan-anh/') || _prefixes.any(path.startsWith);

  static const _newsPerPage = 12;
  static const _codeChars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; // 31 ký tự, bỏ chữ dễ nhầm

  Future<Object?> _load(String name) async =>
      _files[name] ??= shiftFixtureDays(jsonDecode(fixtureFiles[name]!), _now());

  Future<List<Map<String, Object?>>> _list(String name) async =>
      (((await _load(name))! as Map)['items'] as List).cast<Map<String, Object?>>();

  @override
  Future<Object?> get(String path, {Map<String, String>? query, bool interactive = false}) async =>
      withServerDate(await _get(path, query ?? const {}), _now());

  Future<Object?> _get(String path, Map<String, String> query) async {
    final parts = path.split('/'); // ['', 'api', tên, slug?]
    final slug = parts.length > 3 ? parts[3] : null;
    final page = int.tryParse(query['trang'] ?? '') ?? 1;
    switch (parts[2]) {
      case 'trang-chu':
        return {
          ...(await _load('trang_chu'))! as Map<String, Object?>,
          'bay_gio': _now().toIso8601String(),
          'canh_bao': (await _list('canh_bao')).where((w) => w['trang_thai'] == 'dang_hieu_luc').toList(),
        };
      case 'canh-bao':
        return {...(await _load('canh_bao'))! as Map<String, Object?>, 'bay_gio': _now().toIso8601String()};
      case 'danh-muc':
        return _load('danh_muc');
      case 'video':
        return _page(await _list('video'), page, mediaPerPage);
      case 'thu-vien-anh':
        final albums = await _list('thu_vien_anh');
        if (slug != null) return _find(albums, 'slug', slug);
        return _page(
          [
            for (final a in albums) _without(a, const {'anh'}),
          ],
          page,
          mediaPerPage,
        );
      case 'tin-tuc':
        final news = await _list('tin_tuc');
        if (slug != null) return _find(news, 'slug', slug);
        return _newsPage(news, query, page);
      case 'phan-anh' when slug != null:
        return _created[slug.toUpperCase()] ?? _find(await _list('phan_anh'), 'ma', slug.toUpperCase());
    }
    throw const ApiException(ApiErrorKind.notFound, status: 404);
  }

  @override
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers, Duration? timeout}) async {
    if (path == '/api/tro-ly/hoi') return _answer(data);
    if (path == '/api/tro-ly/danh-gia') return {'ok': true};
    if (path != '/api/phan-anh') throw const ApiException(ApiErrorKind.notFound, status: 404);
    final fields = switch (data) {
      final FormData d => {for (final e in d.fields) e.key: e.value},
      final Map<Object?, Object?> m => m['fields'] is Map ? m['fields']! as Map : m,
      _ => const <Object?, Object?>{},
    };
    // Ô bẫy chặn bot của form web: có trường này thì máy chủ từ chối.
    if (fields.containsKey('website')) throw const ApiException(ApiErrorKind.rejected, status: 422);
    final key = headers?['Idempotency-Key'];
    if (key == null) throw const ApiException(ApiErrorKind.rejected, status: 422, message: 'Thiếu Idempotency-Key.');
    // Gặp lại khoá cũ: trả bản ghi đã tạo, không tạo phản ánh mới.
    final old = _submitted[key];
    if (old != null) return _created[old];
    final code = _submitted[key] = List.generate(8, (_) => _codeChars[_random.nextInt(_codeChars.length)]).join();
    final types = (((await _load('danh_muc'))! as Map)['loai_phan_anh'] as List).cast<Map<String, Object?>>();
    final type = types.where((t) => t['khoa'] == fields['loai']).firstOrNull ?? types.last;
    final thon = fields['thon'] as String?;
    final place = fields['vi_tri_mo_ta'] as String?;
    return _created[code] = {
      'ma': code,
      'loai': type['khoa'],
      'loai_nhan': type['nhan'],
      'trang_thai': 'moi',
      'trang_thai_nhan': 'Đã tiếp nhận',
      // Máy chủ ghép tên thôn vào đầu mô tả vị trí.
      'vi_tri_mo_ta': [?thon, ?place].join(' · '),
      'gui_luc': _now().toIso8601String(),
      'cap_nhat_luc': null,
      'tra_loi': null,
    };
  }

  /// Trợ lý AI giả: chọn câu trả lời soạn sẵn theo từ khoá trong câu hỏi.
  Future<Map<String, Object?>> _answer(Object? data) async {
    final q = foldVi(((data as Map?)?['cau_hoi'] as String?) ?? '');
    final file = (await _load('hoi_dap'))! as Map;
    final hit = ((file['items'] as List).cast<Map<String, Object?>>()).firstWhere(
      (a) => (a['tu_khoa']! as List).any((k) => q.contains(k as String)),
      orElse: () => (file['mac_dinh']! as Map).cast<String, Object?>(),
    );
    return {
      'id': _random.nextInt(1 << 31),
      ..._without(hit, const {'tu_khoa'}),
    };
  }

  Map<String, Object?> _newsPage(List<Map<String, Object?>> news, Map<String, String> query, int page) {
    final category = query['chuyen-muc'];
    final q = query['q']?.trim().toLowerCase() ?? '';
    final hits = news.where((n) {
      if (category != null && category.isNotEmpty && n['chuyen_muc'] != category) return false;
      // Như máy chủ: tìm theo tiêu đề và tóm tắt, phân biệt dấu.
      return q.isEmpty || '${n['tieu_de']} ${n['tom_tat'] ?? ''}'.toLowerCase().contains(q);
    }).toList();
    return _page(
      [
        for (final n in hits) _without(n, const {'doan_van', 'nguon', 'tep_dinh_kem'}),
      ],
      page,
      _newsPerPage,
    );
  }

  static Map<String, Object?> _page(List<Map<String, Object?>> all, int page, int perPage) => {
    'items': all.skip((page - 1) * perPage).take(perPage).toList(),
    'trang': page,
    'so_trang': max(1, (all.length / perPage).ceil()),
    'tong': all.length,
  };

  static Map<String, Object?> _find(List<Map<String, Object?>> items, String field, String value) => items.firstWhere(
    (i) => i[field] == value,
    orElse: () => throw const ApiException(ApiErrorKind.notFound, status: 404),
  );

  static Map<String, Object?> _without(Map<String, Object?> m, Set<String> keys) => {
    for (final e in m.entries)
      if (!keys.contains(e.key)) e.key: e.value,
  };
}

/// Chọn nguồn theo đường dẫn: API chưa có thì dùng dữ liệu giả, còn lại gọi máy chủ.
class RoutedJsonApi implements JsonApi {
  RoutedJsonApi(this.http, this.fixture);

  final JsonApi http;
  final JsonApi fixture;

  JsonApi _pick(String path) => FixtureJsonApi.handles(path) ? fixture : http;

  @override
  Future<Object?> get(String path, {Map<String, String>? query, bool interactive = false}) =>
      _pick(path).get(path, query: query, interactive: interactive);

  @override
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers, Duration? timeout}) =>
      _pick(path).post(path, data: data, headers: headers, timeout: timeout);
}

/// Ngày mà mọi mốc giờ trong `assets/fixtures/` lấy làm "hôm nay" (`bay_gio` của tệp).
final fixtureDay = DateTime.utc(2026, 12, 10);

final _vnTime = RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\+07:00$');

/// Dời mọi mốc giờ (dạng `…+07:00`) trong [json] đi trọn số ngày từ [fixtureDay] tới ngày của [now]:
/// bản thử luôn đúng trạng thái (bản tin đang hiệu lực từ hôm qua, chưa hiệu lực từ ngày mai), giữ nguyên giờ trong ngày.
/// Tệp mẫu đặt bản đang hiệu lực từ hôm trước tới hôm sau, nên đúng ở mọi giờ trong ngày.
Object? shiftFixtureDays(Object? json, DateTime now) {
  final vn = now.toUtc().add(const Duration(hours: 7));
  final days = DateTime.utc(vn.year, vn.month, vn.day).difference(fixtureDay).inDays;
  if (days == 0) return json;
  String shift(String s) {
    final t = DateTime.parse('${s.substring(0, 19)}Z').add(Duration(days: days)); // giờ VN viết như UTC
    return '${t.toIso8601String().substring(0, 19)}+07:00';
  }

  Object? walk(Object? v) => switch (v) {
    final String s when _vnTime.hasMatch(s) => shift(s),
    final Map<String, Object?> m => {for (final e in m.entries) e.key: walk(e.value)},
    final List<Object?> l => [for (final x in l) walk(x)],
    _ => v,
  };
  return walk(json);
}
