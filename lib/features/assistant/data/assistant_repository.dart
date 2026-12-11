import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers.dart';
import '../../../core/utils/json.dart';
import '../domain/chat.dart';

/// Lịch sử gửi kèm (`lich_su`) tối đa chừng này mục (mỗi lượt hỏi đáp là 2 mục).
const _historyItems = 20;

/// Mô hình có thể trả lời chậm vài chục giây.
const answerTimeout = Duration(seconds: 90);

/// Cuộc trò chuyện với trợ lý AI trong phiên dùng app (không lưu khi tắt app).
/// API `/api/tro-ly/*` (docs/api-may-chu.md).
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
      for (final t in state.where((t) => t != turn && t.answer != null)) ...[
        {'role': 'user', 'content': t.question},
        {'role': 'assistant', 'content': t.answer!.text},
      ],
    ];
    try {
      final j = await ref
          .read(jsonApiProvider)
          .post(
            '/api/tro-ly/hoi',
            data: {
              'cau_hoi': turn.question,
              'lich_su': history.length > _historyItems ? history.sublist(history.length - _historyItems) : history,
            },
            timeout: answerTimeout,
          );
      turn.answer = Answer.fromJson(j! as Json, time: ref.read(clockProvider)());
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
      await ref.read(jsonApiProvider).post('/api/tro-ly/danh-gia', data: {'id': turn.answer!.id, 'danh_gia': value});
    } catch (_) {}
  }
}

final assistantChatProvider = NotifierProvider<AssistantChat, List<ChatTurn>>(AssistantChat.new);
