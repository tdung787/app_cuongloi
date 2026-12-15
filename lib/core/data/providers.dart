import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamNotifierProviderFamily;

import '../cache/json_cache.dart';
import '../network/error_log.dart';
import '../network/fixture_json_api.dart';
import '../network/http_json_api.dart';
import '../network/json_api.dart';
import 'cached_loader.dart';
import 'user_store.dart';

/// Thư mục dữ liệu của app. Gán trong main (path_provider), trong test dùng thư mục tạm.
/// Dùng thư mục dữ liệu chứ không dùng thư mục cache: hệ điều hành có thể xoá thư mục cache
/// khi máy đầy, mà bản lưu này là thứ người dân cần lúc mất mạng.
final appDirProvider = Provider<Directory>((ref) => throw UnimplementedError('gán appDirProvider trong main'));

/// Giờ "bây giờ" của màn hình (form phản ánh, trợ lý AI), thay được trong test.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final errorLogProvider = Provider((ref) => ErrorLog(File('${ref.watch(appDirProvider).path}/errors.log')));

/// Bản thử nghiệm: build kèm `--dart-define=DU_LIEU_GIA=true` (xem README.md).
/// Chỉ bản này dùng dữ liệu giả cho các API "Cần thêm"; bản không cờ (cả debug) luôn gọi máy chủ.
/// Vì [demoBuild] là hằng số, trình biên dịch bỏ hẳn [FixtureJsonApi] và dữ liệu giả khỏi bản không cờ.
const demoBuild = bool.fromEnvironment('DU_LIEU_GIA');

JsonApi buildJsonApi(HttpJsonApi http, {bool demo = demoBuild}) => demo ? RoutedJsonApi(http, FixtureJsonApi()) : http;

/// Bản thử nghiệm hiện dải "Bản thử - dữ liệu giả" trên đầu mọi màn. Thay được trong test.
final demoBuildProvider = Provider<bool>((ref) => demoBuild);

final jsonApiProvider = Provider<JsonApi>((ref) => buildJsonApi(HttpJsonApi(log: ref.watch(errorLogProvider))));

final jsonCacheProvider = Provider((ref) => JsonCache(Directory('${ref.watch(appDirProvider).path}/cache')));

final userStoreProvider = Provider((ref) => UserStore(Directory('${ref.watch(appDirProvider).path}/user')));

final cachedLoaderProvider = Provider(
  (ref) => CachedLoader(
    api: ref.watch(jsonApiProvider),
    cache: ref.watch(jsonCacheProvider),
    log: ref.watch(errorLogProvider),
    dropSamples: !ref.watch(demoBuildProvider),
  ),
);

typedef LoadFn<T> = Stream<Cached<T>> Function(Ref ref, bool force);

/// Dữ liệu có bộ nhớ đệm. Màn hình `watch` để hiện, gọi [refresh] khi kéo để tải lại.
class CachedNotifier<T> extends StreamNotifier<Cached<T>> {
  CachedNotifier(this._load);

  final LoadFn<T> _load;

  @override
  Stream<Cached<T>> build() => _load(ref, false);

  /// Luôn gọi mạng. Mất mạng thì giữ dữ liệu cũ, đánh dấu offline; chưa có gì thì báo lỗi.
  Future<void> refresh() async {
    try {
      await for (final v in _load(ref, true)) {
        state = AsyncData(v);
      }
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }
}

StreamNotifierProvider<CachedNotifier<T>, Cached<T>> cachedProvider<T>(LoadFn<T> load) =>
    StreamNotifierProvider(() => CachedNotifier(load));

/// Như [cachedProvider], theo tham số (slug, mã, chuyên mục…).
StreamNotifierProviderFamily<CachedNotifier<T>, Cached<T>, A> cachedFamily<T, A>(
  Stream<Cached<T>> Function(Ref ref, A arg, bool force) load,
) => StreamNotifierProvider.family((A arg) => CachedNotifier((ref, force) => load(ref, arg, force)));
