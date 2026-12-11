import '../../../core/utils/json.dart';

/// Câu trả lời của trợ lý (`POST /api/hoi-dap/hoi`).
class Answer {
  Answer.fromJson(Json j)
    : id = j['id']! as int,
      text = j['tra_loi']! as String,
      source = j['nguon'] as String?,
      time = parseTime(j['luc']);

  final int id;
  final String text;

  /// Nguồn của câu trả lời (bản tin, bài cẩm nang…); null là không ghi.
  final String? source;
  final DateTime time;
}

/// Một lượt hỏi đáp. Đang chờ khi chưa có [answer] và chưa [failed].
class ChatTurn {
  ChatTurn(this.question, this.askedAt);

  final String question;
  final DateTime askedAt;
  Answer? answer;
  bool failed = false;

  /// 1 là "Hữu ích", -1 là "Chưa đúng", 0 là chưa đánh giá.
  int rating = 0;

  bool get waiting => answer == null && !failed;
}
