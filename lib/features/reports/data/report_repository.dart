import 'dart:async';
import 'dart:io' show FileSystemException;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cache_policy.dart';
import '../../../core/data/providers.dart';
import '../../../core/data/user_store.dart';
import '../../../core/network/json_api.dart';
import '../../../core/utils/json.dart';
import '../domain/report.dart';
import 'report_photos.dart';

/// Trạng thái một phản ánh theo mã. Mã không có thì lỗi `ApiErrorKind.notFound`.
/// Người dùng đang chờ, nên 429 báo lỗi ngay.
final reportLookupProvider = cachedFamily<ReportLookup, String>(
  (ref, code, force) => ref
      .watch(cachedLoaderProvider)
      .load(
        '/api/phan-anh/${code.toUpperCase()}',
        ttl: CachePolicy.report,
        force: force,
        interactive: true,
        parse: (j) => ReportLookup.fromJson(j! as Json, code: code.toUpperCase()),
      )
      .map((c) {
        // Giờ gửi và loại do máy chủ trả: ghi lại vào "Phản ánh của tôi" để lúc đang tải, lúc mất mạng vẫn đúng.
        if (!c.offline) Future(() => ref.read(reportsProvider.notifier).remember(c.data));
        return c;
      }),
);

/// Gửi phản ánh, trả về mã và giờ máy chủ nhận phản ánh (`gui_luc`; máy chủ trả 201 kèm cả bản ghi). [idempotencyKey]: UUID tạo một lần cho mỗi
/// phản ánh (`uuidV4`), lưu cùng bản nháp và gửi y nguyên ở mọi lần thử, để máy chủ không tạo phản ánh trùng khi mạng
/// đứt lúc chờ trả lời.
Future<({String code, DateTime? createdAt})> submitReport(
  JsonApi api, {
  required String idempotencyKey,
  required Object data,
}) async {
  final json = await api.post('/api/phan-anh', data: data, headers: {'Idempotency-Key': idempotencyKey});
  final code = json is Json ? json['ma'] : null;
  if (code is! String) throw const ApiException(ApiErrorKind.badData);
  final created = (json! as Json)['gui_luc'];
  return (code: code, createdAt: created is String ? DateTime.tryParse(created)?.toLocal() : null);
}

/// Kết quả một lần gửi.
sealed class SendResult {
  const SendResult();
}

class Sent extends SendResult {
  const Sent(this.code);
  final String code;
}

/// Mất mạng, lỗi máy chủ, 409: còn trong hàng chờ, app tự gửi lại.
class Queued extends SendResult {
  const Queued();
}

/// 429: người dùng đang chờ thì báo ngay; app tự gửi thì đợi theo [retryAfter].
class RateLimited extends SendResult {
  const RateLimited(this.retryAfter);
  final Duration? retryAfter;
}

/// 422: dữ liệu sai, phải sửa rồi gửi lại.
class Rejected extends SendResult {
  const Rejected(this.message, this.fieldErrors);
  final String? message;
  final Map<String, String> fieldErrors;
}

class ReportsState {
  const ReportsState({required this.outbox, required this.sent, this.sending = const {}});

  /// Đang chờ gửi và chưa gửi được (có [ReportForm.error]), cũ trước.
  final List<ReportForm> outbox;

  /// Đã gửi, mới nhất trước.
  final List<SentReport> sent;

  /// Khoá các phản ánh đang gửi.
  final Set<String> sending;

  ReportsState copyWith({List<ReportForm>? outbox, List<SentReport>? sent, Set<String>? sending}) =>
      ReportsState(outbox: outbox ?? this.outbox, sent: sent ?? this.sent, sending: sending ?? this.sending);
}

/// Hàng chờ phản ánh và danh sách "Phản ánh của tôi".
///
/// Gửi đúng một lần, kể cả khi tắt app giữa chừng:
/// 1. Bấm Gửi: ghi vào hàng chờ trước, rồi mới gọi mạng ([enqueue], [send]).
/// 2. Máy chủ trả mã: ghi "Phản ánh của tôi" (kèm khoá) trước, rồi mới xoá khỏi hàng chờ.
/// 3. Mở lại app: phản ánh nào trong hàng chờ có khoá đã nằm trong "Phản ánh của tôi" thì bỏ, còn lại gửi lại
///    với cùng khoá; máy chủ đã nhận khoá đó thì trả lại mã cũ, không tạo bản mới.
class ReportsNotifier extends AsyncNotifier<ReportsState> {
  UserStore get _store => ref.read(userStoreProvider);
  ReportPhotos get _photos => ref.read(reportPhotosProvider);

  final _inflight = <String, Future<SendResult>>{};
  final _interactive = <String>{};
  Future<void> _io = Future.value();
  Timer? _retry;
  bool _pumping = false;

  /// Đang đợi sau 429: mở lại app hay kéo tải lại cũng không tự gửi, chỉ "Gửi ngay" mới gửi.
  bool _limited = false;

  /// Còn phản ánh chờ gửi thì thử lại sau chừng này (chưa có thông báo đẩy, chưa theo dõi mạng).
  static const retryEvery = Duration(minutes: 1);

  /// Gặp 429 mà máy chủ không gửi `Retry-After`: đợi lâu hơn lần thử thường để không dồn thêm lượt gọi.
  static const rateLimitWait = Duration(minutes: 5);

  @override
  Future<ReportsState> build() async {
    ref.onDispose(() => _retry?.cancel());
    final outboxJson = await _store.read(UserKey.outbox);
    final sentJson = await _store.read(UserKey.myReports);
    final sent = [
      if (sentJson is List)
        for (final j in sentJson) SentReport.fromJson(j! as Object),
    ];
    final sentKeys = {for (final s in sent) ?s.key};
    final outbox = <ReportForm>[];
    for (final j in outboxJson is List ? outboxJson : const []) {
      final f = ReportForm.fromJson(j as Json);
      if (sentKeys.contains(f.key)) {
        await _photos.delete(f.photos); // tắt app sau khi đã lưu mã, chưa kịp dọn
      } else {
        outbox.add(f);
      }
    }
    if (outbox.length != (outboxJson is List ? outboxJson.length : 0)) {
      await _store.write(UserKey.outbox, [for (final f in outbox) f.toJson()]);
    }
    // Tắt app lúc vừa chuyển bản nháp vào hàng chờ: bản nháp trùng khoá thì bỏ.
    final draft = await _store.read(UserKey.draft);
    if (draft is Json && outbox.any((f) => f.key == draft['key'])) await _store.delete(UserKey.draft);
    Future(sendPending);
    return ReportsState(outbox: outbox, sent: sent);
  }

  void _update(ReportsState Function(ReportsState s) change) {
    if (ref.mounted) state = AsyncData(change(state.requireValue));
  }

  /// Ghi tuần tự, luôn ghi bản mới nhất: "Phản ánh của tôi" trước, hàng chờ sau.
  Future<void> _persist() => _io = _io.then((_) async {
    if (!ref.mounted) return;
    final s = state.requireValue;
    await _store.write(UserKey.myReports, [for (final r in s.sent) r.toJson()]);
    await _store.write(UserKey.outbox, [for (final f in s.outbox) f.toJson()]);
  });

  /// Đưa bản nháp vào hàng chờ (ghi xuống máy trước khi gọi mạng), rồi xoá bản nháp.
  Future<void> enqueue(ReportForm f, DateTime now) async {
    await future;
    f
      ..savedAt = now
      ..error = null
      ..fieldErrors = {};
    _update((s) => s.copyWith(outbox: [...s.outbox.where((o) => o.key != f.key), f]));
    await _persist();
    final draft = await _store.read(UserKey.draft);
    if (draft is Json && draft['key'] == f.key) await _store.delete(UserKey.draft);
  }

  /// Đưa phản ánh trong hàng chờ về làm bản nháp (gửi bị từ chối, hoặc bấm "Sửa"). Giữ nguyên khoá và ảnh.
  Future<void> toDraft(String key) async {
    final f = (await future).outbox.where((o) => o.key == key).firstOrNull;
    if (f == null) return;
    await _store.write(UserKey.draft, f.toJson());
    _update((s) => s.copyWith(outbox: [...s.outbox.where((o) => o.key != key)]));
    await _persist();
  }

  /// "Xoá" một phản ánh chưa gửi, kèm ảnh.
  Future<void> remove(String key) async {
    final f = (await future).outbox.where((o) => o.key == key).firstOrNull;
    if (f == null) return;
    _update((s) => s.copyWith(outbox: [...s.outbox.where((o) => o.key != key)]));
    await _persist();
    await _photos.delete(f.photos);
  }

  /// Gửi một phản ánh trong hàng chờ. Gọi lại khi đang gửi thì chờ chung lần gửi đó, không gửi hai lần.
  /// [interactive]: người dùng đang chờ trên form, không hiện thông báo "Đã gửi phản ánh" ở thanh dưới.
  Future<SendResult> send(String key, {bool interactive = false}) {
    if (interactive) _interactive.add(key);
    return _inflight[key] ??= _send(key).whenComplete(() {
      _inflight.remove(key);
      _interactive.remove(key);
    });
  }

  Future<SendResult> _send(String key) async {
    final s = await future;
    final f = s.outbox.where((o) => o.key == key).firstOrNull;
    if (f == null) {
      final done = s.sent.where((r) => r.key == key).firstOrNull;
      return done == null ? const Queued() : Sent(done.code);
    }
    _update((s) => s.copyWith(sending: {...s.sending, key}));
    try {
      final body = await _photos.payload(f.fields(), f.photos);
      final r = await submitReport(ref.read(jsonApiProvider), idempotencyKey: key, data: body);
      // App đã đóng: lần mở sau gửi lại cùng khoá và nhận lại đúng mã này.
      if (!ref.mounted) return Sent(r.code);
      await _markSent(f, r.code, r.createdAt);
      return Sent(r.code);
    } on ApiException catch (e) {
      switch (e.kind) {
        case ApiErrorKind.rateLimited:
          return RateLimited(e.retryAfter);
        case ApiErrorKind.rejected:
          f
            ..error = e.message ?? 'Máy chủ không nhận phản ánh này.'
            ..fieldErrors = e.errors;
          _update((s) => s.copyWith(outbox: [for (final o in s.outbox) o.key == key ? f : o]));
          await _persist();
          return Rejected(e.message, e.errors);
        default:
          return const Queued();
      }
    } on FileSystemException {
      // Ảnh trong hàng chờ bị mất (máy dọn bộ nhớ): báo như máy chủ từ chối ảnh, để người dùng sửa.
      f.error = 'Không đọc được ảnh đã lưu. Chọn lại ảnh rồi gửi.';
      _update((s) => s.copyWith(outbox: [for (final o in s.outbox) o.key == key ? f : o]));
      await _persist();
      return Rejected(f.error, const {});
    } finally {
      _update((s) => s.copyWith(sending: {...s.sending}..remove(key)));
    }
  }

  Future<void> _markSent(ReportForm f, String code, DateTime? createdAt) async {
    final thumbs = <String>[];
    for (final p in f.photos) {
      try {
        thumbs.add(await _photos.thumbnail(p));
      } on FileSystemException {
        // Không tạo được ảnh thu nhỏ thì thôi: chi tiết bỏ khối ảnh, phản ánh vẫn đã gửi.
      }
    }
    final sent = SentReport(
      code: code,
      // Giờ máy chủ nhận phản ánh, không phải giờ máy. Máy chủ chưa trả thì để trống, lần tra mã đầu tiên điền vào.
      sentAt: createdAt,
      key: f.key,
      type: f.type,
      text: f.text.trim(),
      place: f.placeText.isEmpty ? null : f.placeText,
      thumbs: thumbs,
    );
    _update(
      (s) => s.copyWith(
        sent: s.sent.any((r) => r.code == code) ? s.sent : [sent, ...s.sent],
        outbox: [...s.outbox.where((o) => o.key != f.key)],
      ),
    );
    await _persist();
    await _photos.delete(f.photos); // chỉ giữ bản thu nhỏ
    if (!_interactive.contains(f.key)) ref.read(autoSentProvider.notifier).sent(code);
  }

  /// Ghi giờ gửi và loại sự việc máy chủ trả khi tra mã vào bản lưu trên máy (chỉ khi khác).
  Future<void> remember(ReportLookup l) async {
    if (!ref.mounted) return;
    final s = await future;
    final old = s.sent.where((r) => r.code == l.code).firstOrNull;
    if (old == null) return;
    final (sentAt, type) = (l.sentAt ?? old.sentAt, l.type ?? old.type);
    if (old.sentAt == sentAt && old.type?.key == type?.key) return;
    final updated = SentReport(
      code: old.code,
      sentAt: sentAt,
      key: old.key,
      type: type,
      text: old.text,
      place: old.place,
      thumbs: old.thumbs,
    );
    _update((s) => s.copyWith(sent: [for (final r in s.sent) r.code == l.code ? updated : r]));
    await _persist();
  }

  /// Gửi lần lượt các phản ánh đang chờ (không gửi lại cái máy chủ đã từ chối). Mất mạng thì dừng, hẹn thử lại.
  Future<void> sendPending() async {
    if (_pumping || _limited || !ref.mounted) return;
    _pumping = true;
    Duration? wait;
    try {
      final keys = [
        for (final f in (await future).outbox)
          if (f.error == null) f.key,
      ];
      for (final k in keys) {
        if (!ref.mounted) return;
        final r = await send(k);
        // 429: đợi theo Retry-After, không thử lại sau 1 phút.
        if (r is RateLimited) wait = r.retryAfter ?? rateLimitWait;
        if (r is Queued || r is RateLimited) break;
      }
    } finally {
      _pumping = false;
      _scheduleRetry(wait);
    }
  }

  /// Hẹn lần tự gửi sau. [wait] (từ 429) thay cho hẹn đang có, kể cả hẹn sớm hơn.
  void _scheduleRetry([Duration? wait]) {
    if (!ref.mounted) return;
    if (wait != null) {
      _retry?.cancel();
      _retry = null;
      _limited = true;
    }
    if (_retry != null || !state.requireValue.outbox.any((f) => f.error == null)) {
      _limited = false;
      return;
    }
    _retry = Timer(wait ?? retryEvery, () {
      _retry = null;
      _limited = false;
      sendPending();
    });
  }
}

final reportsProvider = AsyncNotifierProvider<ReportsNotifier, ReportsState>(ReportsNotifier.new);

/// Mã phản ánh app vừa tự gửi từ hàng chờ; app hiện thông báo ngắn "Đã gửi phản ánh, mã …".
class AutoSent extends Notifier<String?> {
  @override
  String? build() => null;

  void sent(String code) => state = code;
}

final autoSentProvider = NotifierProvider<AutoSent, String?>(AutoSent.new);
