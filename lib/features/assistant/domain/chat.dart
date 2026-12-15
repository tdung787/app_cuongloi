import '../../../core/utils/json.dart';

/// Một nguồn của câu trả lời: số `[1]` trong câu trả lời trỏ tới [number].
class AnswerSource {
  AnswerSource.fromJson(Json j) : number = core(intOf(j['so']), 'so'), name = core(textOf(j['ten']), 'ten');

  final int number;
  final String name;
}

/// Câu trả lời của trợ lý (`POST /api/tro-ly/hoi`). Máy chủ không gửi giờ: [time] là giờ app nhận.
/// Cốt lõi: `tra_loi`. `che_do: "du-phong"` (AI tắt) vẫn là câu trả lời bình thường, không phải lỗi.
class Answer {
  Answer.fromJson(Json j, {required this.time})
    : id = intOf(j['id']),
      text = core(textOf(j['tra_loi']), 'tra_loi'),
      sources = parseOptionalList(j['nguon'], AnswerSource.fromJson),
      fallback = j['che_do'] == 'du-phong',
      contacts = [
        for (final c in j['danh_ba'] is List ? j['danh_ba']! as List : const [])
          if (c case {'ten': final String name})
            if (textOf(c['dien_thoai']) ?? textOf(c['tel']) case final number?) (number: number, name: name),
      ];

  /// Để gửi đánh giá; null thì ẩn nút đánh giá.
  final int? id;

  /// Văn bản thuần, có số nguồn `[1]` trỏ tới [sources].
  final String text;
  final List<AnswerSource> sources;
  final DateTime time;

  /// `che_do: "du-phong"`: AI đang tắt, đây là câu trả lời có sẵn.
  final bool fallback;

  /// `danh_ba`: số điện thoại kèm câu trả lời, hiện thành các dòng chạm để gọi.
  final List<({String number, String name})> contacts;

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
