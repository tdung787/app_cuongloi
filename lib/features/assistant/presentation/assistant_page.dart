import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/pressable.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../emergency/emergency_sheet.dart';
import '../data/assistant_repository.dart';
import '../domain/chat.dart';

const _maxQuestion = 500;

/// Dòng dưới câu trả lời khi máy chủ trả `che_do: "du-phong"`.
const fallbackNote = 'Trợ lý AI đang tạm nghỉ, đây là câu trả lời có sẵn.';

/// Hỏi trợ lý AI (mục 6, ảnh 29 và 30). Câu trả lời luôn ghi "Trợ lý AI", cuối màn có lối gọi 112.
class AssistantPage extends ConsumerStatefulWidget {
  const AssistantPage({super.key});

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _ask(String text) {
    final q = text.trim();
    if (q.isEmpty || ref.read(assistantChatProvider.notifier).busy) return;
    _input.clear();
    ref.read(assistantChatProvider.notifier).ask(q);
    // Đang kéo lên xem lượt cũ thì về lượt mới nhất (danh sách đảo chiều: 0 là đáy).
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final turns = ref.watch(assistantChatProvider);
    final busy = turns.any((t) => t.waiting);
    // Nền trắng (ảnh 29, 30) để bong bóng trả lời base-200 nổi lên.
    return ColoredBox(
      color: AppColors.base100,
      child: Column(
        children: [
          Expanded(
            child: turns.isEmpty ? _Intro(onAsk: _ask) : _Conversation(turns: turns, controller: _scroll),
          ),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: AppSize.barTextScaleMax,
            // Ô trống thì bấm gửi không làm gì; chỉ mờ nút khi đang chờ trả lời.
            child: _InputBar(controller: _input, canSend: !busy, onSend: _ask),
          ),
        ],
      ),
    );
  }
}

/// Chưa hỏi gì (ảnh 29): giới thiệu và 4 câu hỏi gợi ý.
class _Intro extends ConsumerWidget {
  const _Intro({required this.onAsk});

  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hamlet = ref.watch(myHamletProvider).value;
    final suggestions = [
      hamlet == null ? 'Đêm nay có rét hại không?' : 'Đêm nay ở $hamlet có rét hại không?',
      'Cần làm gì khi có cảnh báo sạt lở đất?',
      'Khu sơ tán gần nhà tôi ở đâu?',
      'Gửi phản ánh cây đổ thế nào?',
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.card),
      children: [
        const BackLink(label: 'Thêm', fallback: '/them'),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.cardGap, AppSpace.screen, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: AppSize.assistantMark,
                height: AppSize.assistantMark,
                decoration: BoxDecoration(color: AppColors.la50, borderRadius: BorderRadius.circular(AppRadius.card)),
                child: const Icon(LucideIcons.bot, size: AppSize.iconInBox, color: AppColors.la700),
              ),
              const SizedBox(height: AppSpace.card),
              Semantics(header: true, child: Text('Hỏi trợ lý AI', style: AppText.h1)),
              const SizedBox(height: AppSpace.gap),
              Text(
                'Hỏi về thời tiết, cảnh báo, cách ứng phó thiên tai và cách gửi phản ánh.',
                style: AppText.body.copyWith(color: AppColors.ink2),
              ),
              const SizedBox(height: AppSpace.card),
              Text('Câu hỏi gợi ý', style: AppText.fieldLabel.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: AppSpace.gap),
              for (final s in suggestions)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
                  child: _Suggestion(text: s, onPressed: () => onAsk(s)),
                ),
              const _Disclaimer(center: false),
            ],
          ),
        ),
      ],
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.text, required this.onPressed});

  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    semanticLabel: 'Hỏi: $text',
    radius: AppRadius.control,
    builder: (context, pressed) => Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.cardGap),
      decoration: BoxDecoration(
        color: pressed ? AppColors.cham50 : AppColors.base100,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 3),
            child: Icon(LucideIcons.messageCircle, size: AppSize.chipIcon + 2, color: AppColors.la700),
          ),
          const SizedBox(width: AppSpace.gap + AppSpace.xs),
          Expanded(
            child: Text(
              text,
              style: AppText.body.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Các lượt hỏi đáp (ảnh 30). Danh sách đảo chiều để lượt mới nhất luôn nằm sát ô nhập.
class _Conversation extends ConsumerWidget {
  const _Conversation({required this.turns, required this.controller});

  final List<ChatTurn> turns;
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.read(clockProvider)();
    final chat = ref.read(assistantChatProvider.notifier);
    final items = <Widget>[const BackLink(label: 'Thêm', fallback: '/them')];
    DateTime? day;
    for (final t in turns) {
      final d = DateTime(t.askedAt.year, t.askedAt.month, t.askedAt.day);
      if (d != day) {
        day = d;
        final today = d == DateTime(now.year, now.month, now.day);
        items.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.gap),
            child: Text(
              today ? 'Hôm nay, ${ddmm(d)}' : ddmmyyyy(d),
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: AppColors.ink2),
            ),
          ),
        );
      }
      items
        ..add(_Question(turn: t, onRetry: () => chat.retry(t)))
        ..add(_AnswerView(turn: t, onRate: (v) => chat.rate(t, v)));
    }
    items.add(
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpace.screen),
        child: _Disclaimer(center: true),
      ),
    );
    // Danh sách đảo chiều bám đáy: hội thoại ngắn hơn màn thì dồn chỗ trống lên trên dòng "‹ Thêm".
    // Co danh sách theo nội dung và đặt sát trên; dài hơn màn thì nó chiếm hết chỗ và vẫn bám đáy.
    // Co theo nội dung nghĩa là dựng mọi lượt, chấp nhận được vì hội thoại chỉ sống trong một phiên.
    return Align(
      alignment: Alignment.topCenter,
      child: ListView(
        controller: controller,
        reverse: true,
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
        children: items.reversed.toList(),
      ),
    );
  }
}

/// Bong bóng câu hỏi màu primary, sát phải, giờ bên dưới.
class _Question extends StatelessWidget {
  const _Question({required this.turn, required this.onRetry});

  final ChatTurn turn;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpace.section * 2, 0, AppSpace.screen, AppSpace.card),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Semantics(
          label: 'Bạn hỏi lúc ${hhmm(turn.askedAt)}: ${turn.question}',
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.cardGap),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(AppRadius.card),
                topRight: Radius.circular(AppRadius.card),
                bottomLeft: Radius.circular(AppRadius.card),
                bottomRight: Radius.circular(AppSpace.xs),
              ),
            ),
            child: Text(turn.question, style: AppText.body.copyWith(color: AppColors.base100)),
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        ExcludeSemantics(
          child: Text(hhmm(turn.askedAt), style: AppText.caption.copyWith(color: AppColors.ink2)),
        ),
        if (turn.failed) ...[
          const SizedBox(height: AppSpace.gap),
          Semantics(
            liveRegion: true,
            child: Text(
              'Chưa gửi được câu hỏi. Kiểm tra kết nối mạng.',
              textAlign: TextAlign.end,
              style: AppText.bodySm.copyWith(color: AppColors.error),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          AppButton(
            label: 'Thử lại',
            icon: LucideIcons.rotateCw,
            variant: AppButtonVariant.outline,
            size: AppButtonSize.small,
            onPressed: onRetry,
          ),
        ],
      ],
    ),
  );
}

/// Nhãn "Trợ lý AI · giờ", bong bóng base-200 kèm nguồn, hai nút đánh giá.
class _AnswerView extends StatelessWidget {
  const _AnswerView({required this.turn, required this.onRate});

  final ChatTurn turn;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    if (turn.failed) return const SizedBox.shrink();
    final a = turn.answer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.section, AppSpace.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                const Icon(LucideIcons.bot, size: AppSize.chipIcon, color: AppColors.la700),
                const SizedBox(width: AppSpace.xs),
                Flexible(
                  child: Text(
                    a == null ? 'Trợ lý AI' : 'Trợ lý AI · ${hhmm(a.time)}',
                    style: AppText.caption.copyWith(color: AppColors.la700, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs + 2),
          Semantics(
            liveRegion: true,
            label: a == null
                ? 'Trợ lý AI đang trả lời'
                : 'Trợ lý AI trả lời lúc ${hhmm(a.time)}: ${a.text}${a.sources.isEmpty ? '' : '. Nguồn: ${a.sourceText}'}'
                      '${a.fallback ? '. $fallbackNote' : ''}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.all(AppSpace.card),
              decoration: const BoxDecoration(
                color: AppColors.base200,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(AppSpace.xs),
                  topRight: Radius.circular(AppRadius.card),
                  bottomLeft: Radius.circular(AppRadius.card),
                  bottomRight: Radius.circular(AppRadius.card),
                ),
              ),
              child: a == null
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox.square(
                          dimension: AppSize.iconInButton,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.la700),
                        ),
                        const SizedBox(width: AppSpace.gap),
                        Text('Đang trả lời…', style: AppText.body.copyWith(color: AppColors.ink2)),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.text, style: AppText.body),
                        // Danh sách nguồn ở cuối câu trả lời; số [1] trong câu trỏ tới đây.
                        if (a.sources.isNotEmpty) ...[
                          const SizedBox(height: AppSpace.gap),
                          Text('Nguồn:', style: AppText.caption.copyWith(color: AppColors.ink2)),
                          Text(a.sourceText, style: AppText.caption.copyWith(color: AppColors.ink2)),
                        ],
                      ],
                    ),
            ),
          ),
          if (a != null && a.fallback) ...[
            const SizedBox(height: AppSpace.xs),
            ExcludeSemantics(
              child: Text(fallbackNote, style: AppText.caption.copyWith(color: AppColors.ink2)),
            ),
          ],
          if (a != null && a.contacts.isNotEmpty) EmergencyList(numbers: a.contacts),
          if (a?.id != null) ...[
            const SizedBox(height: AppSpace.xs),
            Wrap(
              children: [
                _RateButton(
                  label: 'Hữu ích',
                  icon: LucideIcons.thumbsUp,
                  chosen: turn.rating == 1,
                  onPressed: turn.rating == 0 ? () => _rate(context, 1) : null,
                ),
                _RateButton(
                  label: 'Chưa đúng',
                  icon: LucideIcons.thumbsDown,
                  chosen: turn.rating == -1,
                  onPressed: turn.rating == 0 ? () => _rate(context, -1) : null,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _rate(BuildContext context, int v) {
    onRate(v);
    showAppSnackBar(context, 'Cảm ơn bạn đã góp ý.');
  }
}

class _RateButton extends StatelessWidget {
  const _RateButton({required this.label, required this.icon, required this.chosen, required this.onPressed});

  final String label;
  final IconData icon;
  final bool chosen;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // Đã đánh giá: nút được chọn nền cham-100, nút kia mờ đi.
    final color = onPressed == null && !chosen ? AppColors.muted : AppColors.primary;
    return Pressable(
      onPressed: onPressed,
      selected: chosen,
      semanticLabel: 'Câu trả lời $label',
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gap, vertical: AppSpace.xs),
        decoration: BoxDecoration(
          color: chosen || pressed ? AppColors.cham100 : null,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppSize.iconInButton, color: color),
            const SizedBox(width: AppSpace.gap),
            Text(label, style: AppText.button.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}

/// "Trợ lý AI có thể trả lời sai. Khi nguy hiểm, gọi 112." Chạm thì mở trình gọi với số 112.
class _Disclaimer extends StatelessWidget {
  const _Disclaimer({required this.center});

  final bool center;

  Future<void> _call(BuildContext context) async {
    final ok = await dialNumber('112').catchError((_) => false);
    if (!ok && context.mounted) showAppSnackBar(context, 'Không mở được ứng dụng gọi điện. Hãy bấm số 112 trên máy.');
  }

  @override
  Widget build(BuildContext context) {
    final style = AppText.caption.copyWith(color: AppColors.ink2);
    return Pressable(
      onPressed: () => _call(context),
      semanticLabel: 'Trợ lý AI có thể trả lời sai. Khi nguy hiểm, gọi 112. Chạm để gọi 112.',
      radius: AppRadius.badge,
      builder: (context, pressed) => Container(
        width: double.infinity,
        alignment: center ? Alignment.center : Alignment.centerLeft,
        color: pressed ? AppColors.cham50 : null,
        child: Text.rich(
          TextSpan(
            text: 'Trợ lý AI có thể trả lời sai. Khi nguy hiểm, ',
            children: [
              TextSpan(
                text: 'gọi 112',
                style: style.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.error,
                ),
              ),
              const TextSpan(text: '.'),
            ],
          ),
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: style,
        ),
      ),
    );
  }
}

OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(AppRadius.control),
  borderSide: BorderSide(color: color, width: width),
);

/// Ô nhập câu hỏi và nút gửi nền lá, luôn nằm trên bàn phím.
class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.canSend, required this.onSend});

  final TextEditingController controller;
  final bool canSend;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.cardGap, AppSpace.screen, AppSpace.cardGap),
    decoration: const BoxDecoration(
      color: AppColors.base100,
      border: Border(top: BorderSide(color: AppColors.line)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            minLines: 1,
            maxLines: 4,
            maxLength: _maxQuestion,
            textInputAction: TextInputAction.send,
            onSubmitted: onSend,
            style: AppText.body,
            decoration: InputDecoration(
              hintText: 'Nhập câu hỏi',
              hintStyle: AppText.body.copyWith(color: AppColors.muted),
              counterText: '',
              isDense: true,
              filled: true,
              fillColor: AppColors.base100,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              enabledBorder: _border(AppColors.line, 1),
              focusedBorder: _border(AppColors.primary, 2),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.gap),
        Pressable(
          onPressed: canSend ? () => onSend(controller.text) : null,
          semanticLabel: 'Gửi câu hỏi',
          builder: (context, pressed) => Container(
            width: AppSize.control,
            height: AppSize.control,
            decoration: BoxDecoration(
              color: canSend ? (pressed ? AppColors.la700.withValues(alpha: 0.85) : AppColors.la700) : AppColors.line,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Icon(LucideIcons.send, size: AppSize.icon, color: canSend ? AppColors.base100 : AppColors.muted),
          ),
        ),
      ],
    ),
  );
}
