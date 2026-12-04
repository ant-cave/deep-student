/// Minimal Markdown renderer for chat blocks (B2 scope):
/// headings, bold/italic/inline-code, fenced code blocks, lists, quotes.
/// Visual style free per spec; structure follows upstream chat rendering
/// (thinking collapsed, content rich text).
library;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

/// Renders a markdown-ish string into widgets.
List<Widget> renderMarkdown(String text, TextStyle baseStyle, ColorScheme scheme) {
  final widgets = <Widget>[];
  final lines = text.split('\n');
  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    // Fenced code block
    if (line.trimLeft().startsWith('```')) {
      final lang = line.trim().substring(3).trim();
      final buf = <String>[];
      i++;
      while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
        buf.add(lines[i]);
        i++;
      }
      i++; // closing fence
      widgets.add(_CodeBlock(code: buf.join('\n'), lang: lang, scheme: scheme));
      continue;
    }
    // Heading
    final h = RegExp(r'^(#{1,4})\s+(.*)').firstMatch(line);
    if (h != null) {
      final level = h.group(1)!.length;
      widgets.add(Padding(
        padding: EdgeInsets.only(top: level == 1 ? 10 : 8, bottom: 4),
        child: Text(
          h.group(2)!,
          style: baseStyle.copyWith(
            fontSize: baseStyle.fontSize! + (5 - level) * 1.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ));
      i++;
      continue;
    }
    // Quote
    if (line.trimLeft().startsWith('> ')) {
      final buf = <String>[];
      while (i < lines.length && lines[i].trimLeft().startsWith('> ')) {
        buf.add(lines[i].trimLeft().substring(2));
        i++;
      }
      widgets.add(Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: scheme.primary, width: 3)),
        ),
        child: Text(buf.join('\n'), style: baseStyle.copyWith(color: scheme.onSurfaceVariant)),
      ));
      continue;
    }
    // List item
    final li = RegExp(r'^\s*([-*]|\d+\.)\s+(.*)').firstMatch(line);
    if (li != null) {
      final ordered = RegExp(r'^\s*\d+\.').hasMatch(line);
      widgets.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ordered ? '${li.group(1)} ' : '•  ', style: baseStyle),
            Expanded(child: _InlineMd(text: li.group(2)!, style: baseStyle, scheme: scheme)),
          ],
        ),
      ));
      i++;
      continue;
    }
    if (line.trim().isEmpty) {
      widgets.add(const SizedBox(height: 6));
      i++;
      continue;
    }
    widgets.add(Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: _InlineMd(text: line, style: baseStyle, scheme: scheme),
    ));
    i++;
  }
  return widgets;
}

/// Inline markdown: **bold**, *italic*, `code`.
class _InlineMd extends StatelessWidget {
  final String text;
  final TextStyle style;
  final ColorScheme scheme;

  const _InlineMd({required this.text, required this.style, required this.scheme});

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*(.+?)\*\*|\*(.+?)\*|`(.+?)`)');
    var last = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      if (m.group(2) != null) {
        spans.add(TextSpan(text: m.group(2), style: style.copyWith(fontWeight: FontWeight.w700)));
      } else if (m.group(3) != null) {
        spans.add(TextSpan(text: m.group(3), style: style.copyWith(fontStyle: FontStyle.italic)));
      } else if (m.group(4) != null) {
        spans.add(TextSpan(
          text: m.group(4),
          style: style.copyWith(
            fontFamily: 'monospace',
            fontSize: style.fontSize! - 1,
            color: scheme.primary,
            backgroundColor: scheme.primary.withValues(alpha: 0.10),
          ),
        ));
      }
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return SelectableText.rich(
      TextSpan(children: spans, style: style),
      onTap: null,
    );
  }
}

class _CodeBlock extends StatelessWidget {
  final String code;
  final String lang;
  final ColorScheme scheme;

  const _CodeBlock({required this.code, required this.lang, required this.scheme});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (lang.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(lang, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
          ),
        SelectableText(code,
            style: TextStyle(fontFamily: 'monospace', fontSize: 12.5, color: scheme.onSurface)),
      ]),
    );
  }
}
