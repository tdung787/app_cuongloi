import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart' show FormData;

import '../utils/text.dart';
import 'fixtures.g.dart';
import 'json_api.dart';

/// Dữ liệu giả trong `assets/fixtures/` cho các API "Cần thêm" của đặc tả (chỉ bản thử nghiệm DU_LIEU_GIA=true, xem [buildJsonApi]).
/// Làm như máy chủ: lọc, tìm, chia trang, 404, Idempotency-Key.
/// Máy chủ có API nào thì xoá đường dẫn đó khỏi [handles].
class FixtureJsonApi implements JsonApi {
  FixtureJsonApi({Random? random, DateTime Function()? now}) : _random = random ?? Random(), _now = now ?? DateTime.now;

  final Random _random;
  final DateTime Function() _now; // giờ của "máy chủ"
  final _files = <String, Object?>{};
  final _submitted = <String, String>{}; // Idempotency-Key → mã phản ánh
  final _created = <String, Map<String, Object?>>{}; // mã → bản tra cứu của phản ánh vừa gửi

  /// Số phản ánh đã tạo (mỗi Idempotency-Key một phản ánh).
  int get createdCount => _submitted.length;

  static const _prefixes = [
    '/api/trang-chu',
    '/api/canh-bao',
    '/api/tin-tuc',
    '/api/thu-vien-anh',
    '/api/video',
    '/api/hoi-dap/',
  ];
  static const _exact = ['/api/danh-muc', '/api/phan-anh'];

  static bool handles(String path) =>
      _exact.contains(path) || path.startsWith('/api/phan-anh/') || _prefixes.any(path.startsWith);

  static const _newsPerPage = 12;
  static const _codeChars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; // 31 ký tự, bỏ chữ dễ nhầm

  Future<Object?> _load(String name) async => _files[name] ??= jsonDecode(fixtureFiles[name]!);

  Future<List<Map<String, Object?>>> _list(String name) async =>
      (((await _load(name))! as Map)['data'] as List).cast<Map<String, Object?>>();

  @override
  Future<Object?> get(String path, {Map<String, String>? query, bool interactive = false}) async {
    final parts = path.split('/'); // ['', 'api', tên, slug?]
    final slug = parts.length > 3 ? parts[3] : null;
    switch (parts[2]) {
      case 'trang-chu':
        final home = Map<String, Object?>.of((await _load('trang_chu'))! as Map<String, Object?>);
        home['canh_bao'] = (await _list('canh_bao')).where((w) => w['trang_thai'] == 'dang-hieu-luc').toList();
        return home;
      case 'canh-bao':
        return _load('canh_bao');
      case 'danh-muc':
        return _load('danh_muc');
      case 'video':
        return _load('video');
      case 'thu-vien-anh':
        final albums = await _list('thu_vien_anh');
        if (slug != null) return _find(albums, 'slug', slug);
        return {
          'data': [for (final a in albums) _without(a, 'anh')],
        };
      case 'tin-tuc':
        final news = await _list('tin_tuc');
        if (slug != null) return _find(news, 'slug', slug);
        return _newsPage(news, query ?? const {});
      case 'phan-anh' when slug != null:
        return _created[slug.toUpperCase()] ?? _find(await _list('phan_anh'), 'ma', slug.toUpperCase());
    }
    throw const ApiException(ApiErrorKind.notFound, status: 404);
  }

  @override
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers}) async {
    if (path == '/api/hoi-dap/hoi') return _answer(data);
    if (path == '/api/hoi-dap/danh-gia') return {'ok': true};
    if (path != '/api/phan-anh') throw const ApiException(ApiErrorKind.notFound, status: 404);
    final key = headers?['Idempotency-Key'];
    if (key == null) throw const ApiException(ApiErrorKind.rejected, status: 422, message: 'Thiếu Idempotency-Key.');
    // Gặp lại khoá cũ: trả mã đã tạo, không tạo phản ánh mới.
    final old = _submitted[key];
    if (old != null) return {'ma': old, 'created_at': _created[old]!['created_at']};
    final code = _submitted[key] = List.generate(8, (_) => _codeChars[_random.nextInt(_codeChars.length)]).join();
    final fields = switch (data) {
      final FormData d => {for (final e in d.fields) e.key: e.value},
      final Map<Object?, Object?> m => m['fields'] is Map ? m['fields']! as Map : m,
      _ => const <Object?, Object?>{},
    };
    final types = (((await _load('danh_muc'))! as Map)['loai_phan_anh'] as List).cast<Map<String, Object?>>();
    final type = types.where((t) => t['khoa'] == fields['loai']).firstOrNull ?? types.last;
    _created[code] = {
      'ma': code,
      'loai': type,
      'trang_thai': 'da-tiep-nhan',
      'created_at': _now().toIso8601String(),
      'xu_ly_luc': null,
      'tra_loi': null,
      'vi_tri_mo_ta': fields['vi_tri_mo_ta'],
    };
    return {'ma': code, 'created_at': _created[code]!['created_at']};
  }

  /// Trợ lý AI giả: chọn câu trả lời soạn sẵn theo từ khoá trong câu hỏi.
  Future<Map<String, Object?>> _answer(Object? data) async {
    final q = foldVi(((data as Map?)?['cau_hoi'] as String?) ?? '');
    final file = (await _load('hoi_dap'))! as Map;
    final hit = ((file['data'] as List).cast<Map<String, Object?>>()).firstWhere(
      (a) => (a['tu_khoa']! as List).any((k) => q.contains(k as String)),
      orElse: () => (file['mac_dinh']! as Map).cast<String, Object?>(),
    );
    return {
      'id': _random.nextInt(1 << 31),
      'tra_loi': hit['tra_loi'],
      'nguon': hit['nguon'],
      'luc': _now().toIso8601String(),
    };
  }

  Map<String, Object?> _newsPage(List<Map<String, Object?>> news, Map<String, String> query) {
    final category = query['chuyen-muc'];
    final q = foldVi(query['q'] ?? '').trim();
    final page = int.tryParse(query['trang'] ?? '') ?? 1;
    final hits = news.where((n) {
      if (category != null && category.isNotEmpty && (n['chuyen_muc']! as Map)['khoa'] != category) return false;
      return q.isEmpty || foldVi(n['tieu_de']! as String).contains(q);
    }).toList();
    final pages = max(1, (hits.length / _newsPerPage).ceil());
    return {
      'data': [
        for (final n in hits.skip((page - 1) * _newsPerPage).take(_newsPerPage)) _without(n, 'noi_dung_html', 'tep'),
      ],
      'trang': page,
      'so_trang': pages,
      'tong': hits.length,
    };
  }

  static Map<String, Object?> _find(List<Map<String, Object?>> items, String field, String value) => items.firstWhere(
    (i) => i[field] == value,
    orElse: () => throw const ApiException(ApiErrorKind.notFound, status: 404),
  );

  static Map<String, Object?> _without(Map<String, Object?> m, String a, [String? b]) => {
    for (final e in m.entries)
      if (e.key != a && e.key != b) e.key: e.value,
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
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers}) =>
      _pick(path).post(path, data: data, headers: headers);
}
