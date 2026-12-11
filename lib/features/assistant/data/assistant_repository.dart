import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/chat.dart';

/// Gửi kèm chừng này lượt gần nhất làm ngữ cảnh (`lich_su`).
const _historyTurns = 5;

/// Cuộc trò chuyện với trợ lý AI trong phiên dùng app (không lưu khi tắt app).
/// API `/api/hoi-dap/*` là bản sao của `/hoi-dap/*` trên web, bỏ CSRF (xem docs/api-hop-dong.md).
class AssistantChat extends Notifier<List<ChatTurn>> {
  @override
  List<ChatTurn> build() => [];

  bool get busy => state.any((t) => t.waiting);

  Future<void> ask(String question) async {
    final turn = ChatTurn(question, ref.read(clockProvider)());
    state = [...state, turn];
    await _send(turn);
  }

  Future<void> retry(ChatTurn turn) async {
    turn.failed = false;
    state = [...state];
    await _send(turn);
  }

  Future<void> _send(ChatTurn turn) async {
    final history = [
      for (final t
          in state.where((t) => t != turn && t.answer != null).toList().reversed.take(_historyTurns).toList().reversed)
        {'hoi': t.question, 'dap': t.answer!.text},
    ];
    try {
      final j = await ref
          .read(jsonApiProvider)
          .post('/api/hoi-dap/hoi', data: {'cau_hoi': turn.question, 'lich_su': history});
      turn.answer = Answer.fromJson(j! as Json);
    } catch (_) {
      turn.failed = true;
    }
    if (ref.mounted) state = [...state];
  }

  /// Đánh giá một lần; gửi không được thì thôi, không làm phiền người dùng.
  Future<void> rate(ChatTurn turn, int value) async {
    if (turn.rating != 0 || turn.answer == null) return;
    turn.rating = value;
    state = [...state];
    try {
      await ref.read(jsonApiProvider).post('/api/hoi-dap/danh-gia', data: {'id': turn.answer!.id, 'danh_gia': value});
    } catch (_) {}
  }
}

final assistantChatProvider = NotifierProvider<AssistantChat, List<ChatTurn>>(AssistantChat.new);
