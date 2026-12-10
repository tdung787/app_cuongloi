import 'package:flutter/gestures.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';

const _blockTags = {'p', 'div', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'ul', 'ol', 'blockquote', 'figure', 'img', 'table'};

String _collapse(String s) => s.replaceAll(RegExp(r'\s+'), ' ');

/// Văn bản thuần của bài, mỗi khối một đoạn (cho "Nghe bài").
List<String> htmlParagraphs(String source) {
  final out = <String>[];
  void walk(dom.Node n) {
    if (n is dom.Element && const {'p', 'li', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'blockquote'}.contains(n.localName)) {
      final t = _collapse(n.text).trim();
      if (t.isNotEmpty) out.add(t);
      return;
    }
    if (n is dom.Text) {
      final t = _collapse(n.text).trim();
      if (t.isNotEmpty) out.add(t);
      return;
    }
    n.nodes.forEach(walk);
  }

  html.parse(source).body?.nodes.forEach(walk);
  return out;
}

/// Nội dung bài từ HTML máy chủ đã lọc: đoạn, tiêu đề, danh sách, trích dẫn, ảnh, chữ đậm và nghiêng, liên kết.
/// Thẻ khác thì hiện phần chữ bên trong.
class ArticleHtml extends StatefulWidget {
  const ArticleHtml({super.key, required this.html, required this.style, required this.onLink});

  final String html;

  /// Kiểu chữ nội dung (body-lg nhân cỡ chữ người dùng chọn).
  final TextStyle style;
  final ValueChanged<Uri> onLink;

  @override
  State<ArticleHtml> createState() => _ArticleHtmlState();
}

class _ArticleHtmlState extends State<ArticleHtml> {
  final _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  List<InlineSpan> _inline(dom.Node node, TextStyle style) {
    if (node is dom.Text) return [TextSpan(text: _collapse(node.text), style: style)];
    if (node is! dom.Element) return const [];
    switch (node.localName) {
      case 'br':
        return [TextSpan(text: '\n', style: style)];
      case 'strong' || 'b':
        style = style.copyWith(fontWeight: FontWeight.w600);
      case 'em' || 'i':
        style = style.copyWith(fontStyle: FontStyle.italic);
      case 'a':
        final href = Uri.tryParse(node.attributes['href'] ?? '');
        if (href != null && href.hasScheme) {
          final r = TapGestureRecognizer()..onTap = () => widget.onLink(href);
          _recognizers.add(r);
          return [
            TextSpan(
              text: _collapse(node.text),
              recognizer: r,
              style: style.copyWith(color: AppColors.primary, decoration: TextDecoration.underline),
            ),
          ];
        }
    }
    return [for (final c in node.nodes) ..._inline(c, style)];
  }

  Widget? _paragraph(List<dom.Node> nodes, TextStyle style) {
    final spans = [for (final n in nodes) ..._inline(n, style)];
    final text = spans.map((s) => s.toPlainText()).join();
    if (text.trim().isEmpty) return null;
    // Bỏ khoảng trắng thừa đầu và cuối đoạn do HTML xuống dòng.
    if (spans.first case TextSpan(:final text?, :final style?, :final recognizer) when recognizer == null) {
      spans.first = TextSpan(text: text.trimLeft(), style: style);
    }
    if (spans.last case TextSpan(:final text?, :final style?, :final recognizer) when recognizer == null) {
      spans.last = TextSpan(text: text.trimRight(), style: style);
    }
    return Text.rich(TextSpan(children: spans));
  }

  List<Widget> _blocks(List<dom.Node> nodes) {
    final style = widget.style;
    final out = <Widget>[];
    final inline = <dom.Node>[];
    void flush() {
      if (inline.isEmpty) return;
      final p = _paragraph(List.of(inline), style);
      if (p != null) out.add(p);
      inline.clear();
    }

    for (final n in nodes) {
      if (n is! dom.Element || !_blockTags.contains(n.localName)) {
        inline.add(n);
        continue;
      }
      flush();
      switch (n.localName) {
        case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
          final h = _paragraph(n.nodes, AppText.h3.copyWith(color: AppColors.ink));
          if (h != null) out.add(Semantics(header: true, child: h));
        case 'ul' || 'ol':
          final items = n.children.where((c) => c.localName == 'li').toList();
          for (var i = 0; i < items.length; i++) {
            final p = _paragraph(items[i].nodes, style);
            if (p == null) continue;
            out.add(
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: AppSpace.section,
                    child: Text(n.localName == 'ol' ? '${i + 1}.' : '•', style: style),
                  ),
                  Expanded(child: p),
                ],
              ),
            );
          }
        case 'blockquote':
          out.add(
            Container(
              padding: const EdgeInsets.only(left: AppSpace.cardGap),
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: AppColors.line, width: AppSize.warningBorder),
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _spaced(_blocks(n.nodes))),
            ),
          );
        case 'img':
          final src = n.attributes['src'];
          if (src != null && src.startsWith('http')) out.add(_Picture(src, alt: n.attributes['alt']));
        default: // div, figure, table: lấy các khối bên trong
          out.addAll(_blocks(n.nodes));
      }
    }
    flush();
    return out;
  }

  static List<Widget> _spaced(List<Widget> blocks) => [
    for (var i = 0; i < blocks.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.cardGap), blocks[i]],
  ];

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final body = html.parse(widget.html).body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _spaced(_blocks(body?.nodes.toList() ?? const [])),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture(this.url, {this.alt});

  final String url;
  final String? alt;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: alt,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: LayoutBuilder(
        builder: (context, c) => Image.network(
          url,
          width: c.maxWidth,
          fit: BoxFit.fitWidth,
          cacheWidth: (c.maxWidth * MediaQuery.devicePixelRatioOf(context)).round(), // đỡ tốn RAM
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    ),
  );
}
