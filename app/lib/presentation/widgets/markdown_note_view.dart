import 'package:material_ui/material_ui.dart';

import '../theme/nook_theme.dart';

/// Shared typography grid constants locking handwriting text strictly to ruled lines.
const double kNotebookLineHeight = 32.0;
const String kNotebookHandwritingFont = 'NookHandwriting';

/// Cute handwriting Markdown renderer locked to an exact vertical ruled-line grid.
///
/// Every block element (body, headings, bullets, checkboxes, blockquotes, blank lines)
/// occupies an exact integer multiple of [lineHeight] via `StrutStyle(forceStrutHeight: true)`
/// and zero vertical padding/margin so baselines never drift away from the paper rules.
class MarkdownNoteView extends StatelessWidget {
  const MarkdownNoteView({
    super.key,
    required this.markdown,
    this.inkColor,
    this.mutedColor,
    this.onToggleCheckbox,
    this.fontFamily = kNotebookHandwritingFont,
    this.lineHeight = kNotebookLineHeight,
    this.showRuledLines = false,
    this.minRuledLines = 11,
  });

  final String markdown;
  final Color? inkColor;
  final Color? mutedColor;
  final void Function(int lineIndex, bool checked)? onToggleCheckbox;
  final String fontFamily;
  final double lineHeight;
  final bool showRuledLines;
  final int minRuledLines;

  StrutStyle _lockedStrut(double fontSize) {
    return StrutStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: lineHeight / fontSize,
      leading: 0,
      forceStrutHeight: true,
    );
  }

  TextStyle _lineStyle({
    required double fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.w400,
    FontStyle fontStyle = FontStyle.normal,
    TextDecoration? decoration,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: lineHeight / fontSize,
      leadingDistribution: TextLeadingDistribution.even,
      color: color,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      decoration: decoration,
    );
  }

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
            style: baseStyle.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (codeText != null) {
        // Use pure TextSpan (never WidgetSpan) so line metrics remain exact multiples of lineHeight.
        spans.add(
          TextSpan(
            text: ' $codeText ',
            style: baseStyle.copyWith(
              color: accentColor,
              backgroundColor: codeBg,
              fontWeight: FontWeight.w600,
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
        : const Color(0x1AE5B99E);
    final accent = palette.notebookStampAccent;

    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trimRight();
      if (line.trim().isEmpty) {
        widgets.add(SizedBox(height: lineHeight));
        continue;
      }

      if (line.startsWith('### ')) {
        final style = _lineStyle(
          fontSize: 17.5,
          color: ink,
          fontWeight: FontWeight.w700,
        );
        widgets.add(
          Text.rich(
            TextSpan(
              style: style,
              children: _parseInlineSpans(
                line.substring(4),
                baseStyle: style,
                codeBg: codeBg,
                accentColor: accent,
              ),
            ),
            strutStyle: _lockedStrut(17.5),
          ),
        );
      } else if (line.startsWith('## ')) {
        final style = _lineStyle(
          fontSize: 18.5,
          color: accent,
          fontWeight: FontWeight.w700,
        );
        widgets.add(
          Text.rich(
            TextSpan(
              style: style,
              children: _parseInlineSpans(
                line.substring(3),
                baseStyle: style,
                codeBg: codeBg,
                accentColor: accent,
              ),
            ),
            strutStyle: _lockedStrut(18.5),
          ),
        );
      } else if (line.startsWith('# ')) {
        final style = _lineStyle(
          fontSize: 20.0,
          color: ink,
          fontWeight: FontWeight.w700,
        );
        widgets.add(
          Text.rich(
            TextSpan(
              style: style,
              children: _parseInlineSpans(
                line.substring(2),
                baseStyle: style,
                codeBg: codeBg,
                accentColor: accent,
              ),
            ),
            strutStyle: _lockedStrut(20.0),
          ),
        );
      } else if (line.startsWith('> ')) {
        final style = _lineStyle(
          fontSize: 15.5,
          color: muted,
          fontStyle: FontStyle.italic,
        );
        widgets.add(
          Container(
            width: double.infinity,
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.only(left: 10, right: 6),
            decoration: BoxDecoration(
              color: quoteBg,
              border: Border(left: BorderSide(color: accent, width: 3)),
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
              strutStyle: _lockedStrut(15.5),
            ),
          ),
        );
      } else if (line.startsWith('- [ ] ') ||
          line.startsWith('- [x] ') ||
          line.startsWith('- [X] ')) {
        final checked = line.startsWith('- [x] ') || line.startsWith('- [X] ');
        final lineIndex = i;
        final style = _lineStyle(
          fontSize: 16.5,
          color: checked ? palette.notebookInkMuted : ink,
          decoration: checked ? TextDecoration.lineThrough : null,
        );
        widgets.add(
          InkWell(
            key: Key('note_checkbox_line_$lineIndex'),
            onTap: onToggleCheckbox == null
                ? null
                : () => onToggleCheckbox!(lineIndex, !checked),
            borderRadius: BorderRadius.circular(6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  height: lineHeight,
                  width: 26,
                  child: Center(
                    child: Icon(
                      checked
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      size: 19,
                      color: checked
                          ? palette.accentPrimary
                          : palette.notebookStampAccent,
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: style,
                      children: _parseInlineSpans(
                        line.substring(6),
                        baseStyle: style,
                        codeBg: codeBg,
                        accentColor: accent,
                      ),
                    ),
                    strutStyle: _lockedStrut(16.5),
                  ),
                ),
              ],
            ),
          ),
        );
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        final style = _lineStyle(fontSize: 16.5, color: ink);
        widgets.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                height: lineHeight,
                width: 20,
                child: Center(
                  child: Container(
                    width: 6.5,
                    height: 6.5,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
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
                  strutStyle: _lockedStrut(16.5),
                ),
              ),
            ],
          ),
        );
      } else {
        final style = _lineStyle(fontSize: 16.5, color: ink);
        widgets.add(
          Text.rich(
            TextSpan(
              style: style,
              children: _parseInlineSpans(
                line,
                baseStyle: style,
                codeBg: codeBg,
                accentColor: accent,
              ),
            ),
            strutStyle: _lockedStrut(16.5),
          ),
        );
      }
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );

    if (!showRuledLines) {
      return content;
    }

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minRuledLines * lineHeight),
      child: CustomPaint(
        painter: _RuledLinesPainter(
          lineHeight: lineHeight,
          lineColor: palette.notebookRuledLine,
          baselineOffset: 5.5,
        ),
        child: content,
      ),
    );
  }
}

class _RuledLinesPainter extends CustomPainter {
  _RuledLinesPainter({
    required this.lineHeight,
    required this.lineColor,
    required this.baselineOffset,
  });

  final double lineHeight;
  final Color lineColor;
  final double baselineOffset;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0;
    for (
      var y = lineHeight - baselineOffset;
      y <= size.height + 0.5;
      y += lineHeight
    ) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RuledLinesPainter oldDelegate) {
    return oldDelegate.lineHeight != lineHeight ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.baselineOffset != baselineOffset;
  }
}
