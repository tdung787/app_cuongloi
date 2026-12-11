import '../../../core/utils/json.dart';

/// Một nguồn của câu trả lời: số `[1]` trong câu trả lời trỏ tới [number].
class AnswerSource {
  AnswerSource.fromJson(Json j) : number = (j['so']! as num).toInt(), name = j['ten']! as String;

  final int number;
  final String name;
}

/// Câu trả lời của trợ lý (`POST /api/tro-ly/hoi`). Máy chủ không gửi giờ: [time] là giờ app nhận.
/// `che_do: "du-phong"` (AI tắt) vẫn là câu trả lời bình thường, không phải lỗi.
class Answer {
  Answer.fromJson(Json j, {required this.time})
    : id = j['id']! as int,
      text = j['tra_loi']! as String,
      sources = parseList(j['nguon'] ?? const [], AnswerSource.fromJson);

  final int id;

  /// Văn bản thuần, có số nguồn `[1]` trỏ tới [sources].
  final String text;
  final List<AnswerSource> sources;
  final DateTime time;

  /// "[1] Bản tin cảnh báo rét hại" mỗi nguồn một dòng; rỗng khi không có nguồn.
  String get sourceText => [for (final s in sources) '[${s.number}] ${s.name}'].join('\n');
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
