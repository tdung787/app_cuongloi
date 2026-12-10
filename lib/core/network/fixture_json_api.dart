import 'dart:convert';
import 'dart:math';

import '../utils/text.dart';
import 'fixtures.g.dart';
import 'json_api.dart';

/// Dữ liệu giả trong `assets/fixtures/` cho các API "Cần thêm" của đặc tả (chỉ bản debug, xem [buildJsonApi]).
/// Làm như máy chủ: lọc, tìm, chia trang, 404, Idempotency-Key.
/// Máy chủ có API nào thì xoá đường dẫn đó khỏi [handles].
class FixtureJsonApi implements JsonApi {
  FixtureJsonApi({Random? random}) : _random = random ?? Random();

  final Random _random;
  final _files = <String, Object?>{};
  final _submitted = <String, String>{}; // Idempotency-Key → mã phản ánh

  static const _prefixes = ['/api/trang-chu', '/api/canh-bao', '/api/tin-tuc', '/api/thu-vien-anh', '/api/video'];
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
        return _find(await _list('phan_anh'), 'ma', slug.toUpperCase());
    }
    throw const ApiException(ApiErrorKind.notFound, status: 404);
  }

  @override
  Future<Object?> post(String path, {Object? data, Map<String, String>? headers}) async {
    if (path != '/api/phan-anh') throw const ApiException(ApiErrorKind.notFound, status: 404);
    final key = headers?['Idempotency-Key'];
    if (key == null) throw const ApiException(ApiErrorKind.rejected, status: 422, message: 'Thiếu Idempotency-Key.');
    // Gặp lại khoá cũ: trả mã đã tạo, không tạo phản ánh mới.
    final code = _submitted[key] ??= List.generate(8, (_) => _codeChars[_random.nextInt(_codeChars.length)]).join();
    return {'ma': code};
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
