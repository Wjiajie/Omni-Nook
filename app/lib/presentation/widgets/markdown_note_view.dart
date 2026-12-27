import 'package:material_ui/material_ui.dart';

import '../theme/nook_theme.dart';

/// Notebook-styled Markdown renderer supporting headings, blockquotes, lists,
/// inline `**bold**` / `` `code` ``, and interactive `- [ ]` / `- [x]` checkboxes.
class MarkdownNoteView extends StatelessWidget {
  const MarkdownNoteView({
    super.key,
    required this.markdown,
    this.inkColor,
    this.mutedColor,
    this.onToggleCheckbox,
  });

  final String markdown;
  final Color? inkColor;
  final Color? mutedColor;
  final void Function(int lineIndex, bool checked)? onToggleCheckbox;

  List<InlineSpan> _parseInlineSpans(
    String text, {
    required TextStyle baseStyle,
    required Color codeBg,
    required Color accentColor,
  }) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`');
    var cursor = 0;

    for (final match in pattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      final boldText = match.group(1);
      final codeText = match.group(2);
      if (boldText != null) {
        spans.add(
          TextSpan(
            text: boldText,
            style: baseStyle.copyWith(fontWeight: FontWeight.w800),
          ),
        );
      } else if (codeText != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: codeBg,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                codeText,
                style: baseStyle.copyWith(
                  fontSize: (baseStyle.fontSize ?? 15) - 1,
                  fontFamily: 'monospace',
                  color: accentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        );
      }
      cursor = match.end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    if (spans.isEmpty) {
      spans.add(TextSpan(text: text));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final ink = inkColor ?? palette.notebookInk;
    final muted = mutedColor ?? palette.notebookInkSecondary;
    final quoteBg = palette.notebookQuoteBg;
    final codeBg = palette.isDark
        ? const Color(0x33FFFFFF)
        : const Color(0x14000000);
    final accent = palette.notebookStampAccent;

    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trimRight();
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 10));
        continue;
      }
      if (line.startsWith('### ')) {
        final style = TextStyle(
          color: ink,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          height: 1.5,
        );
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Text.rich(
              TextSpan(
                style: style,
                children: _parseInlineSpans(
                  line.substring(4),
                  baseStyle: style,
                  codeBg: codeBg,
                  accentColor: accent,
                ),
              ),
            ),
          ),
        );
      } else if (line.startsWith('## ')) {
        final style = TextStyle(
          color: ink,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          height: 1.4,
        );
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: Text.rich(
              TextSpan(
                style: style,
                children: _parseInlineSpans(
                  line.substring(3),
                  baseStyle: style,
                  codeBg: codeBg,
                  accentColor: accent,
                ),
              ),
            ),
          ),
        );
      } else if (line.startsWith('# ')) {
        final style = TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          height: 1.35,
        );
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 6),
            child: Text.rich(
              TextSpan(
                style: style,
                children: _parseInlineSpans(
                  line.substring(2),
                  baseStyle: style,
                  codeBg: codeBg,
                  accentColor: accent,
                ),
              ),
            ),
          ),
        );
      } else if (line.startsWith('> ')) {
        final style = TextStyle(
          color: muted,
          fontSize: 14.5,
          height: 1.65,
          fontStyle: FontStyle.italic,
        );
        widgets.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: 5),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: quoteBg,
              border: Border(left: BorderSide(color: accent, width: 3)),
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
                bottomRight: Radius.circular(8),
              ),
            ),
            child: Text.rich(
              TextSpan(
                style: style,
                children: _parseInlineSpans(
                  line.substring(2),
                  baseStyle: style,
                  codeBg: codeBg,
                  accentColor: accent,
                ),
              ),
            ),
          ),
        );
      } else if (line.startsWith('- [ ] ') ||
          line.startsWith('- [x] ') ||
          line.startsWith('- [X] ')) {
        final checked = line.startsWith('- [x] ') || line.startsWith('- [X] ');
        final lineIndex = i;
        final textStyle = TextStyle(
          color: checked ? palette.notebookInkMuted : ink,
          fontSize: 15,
          height: 1.55,
          decoration: checked ? TextDecoration.lineThrough : null,
        );
        widgets.add(
          InkWell(
            key: Key('note_checkbox_line_$lineIndex'),
            onTap: onToggleCheckbox == null
                ? null
                : () => onToggleCheckbox!(lineIndex, !checked),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 8),
                    child: Icon(
                      checked
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      size: 19,
                      color: checked
                          ? palette.accentPrimary
                          : palette.notebookInkMuted,
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: textStyle,
                        children: _parseInlineSpans(
                          line.substring(6),
                          baseStyle: textStyle,
                          codeBg: codeBg,
                          accentColor: accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        final style = TextStyle(color: ink, fontSize: 15, height: 1.65);
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 9, right: 10),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: style,
                      children: _parseInlineSpans(
                        line.substring(2),
                        baseStyle: style,
                        codeBg: codeBg,
                        accentColor: accent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        final style = TextStyle(color: ink, fontSize: 15.5, height: 1.75);
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text.rich(
              TextSpan(
                style: style,
                children: _parseInlineSpans(
                  line,
                  baseStyle: style,
                  codeBg: codeBg,
                  accentColor: accent,
                ),
              ),
            ),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }
}
