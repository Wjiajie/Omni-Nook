import 'package:material_ui/material_ui.dart';

import '../theme/nook_theme.dart';

/// Clean editorial Markdown renderer tailored for Omni-Nook's paper-like Daily Notes
/// without introducing heavy third-party Material 2 coupling.
class MarkdownNoteView extends StatelessWidget {
  const MarkdownNoteView({
    super.key,
    required this.markdown,
    this.inkColor = NookColors.paperInk,
    this.mutedColor = NookColors.paperMutedInk,
  });

  final String markdown;
  final Color inkColor;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];

    for (final rawLine in lines) {
      final line = rawLine.trimRight();
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 8));
        continue;
      }
      if (line.startsWith('### ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Text(
              line.substring(4),
              style: TextStyle(
                color: inkColor,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ),
        );
      } else if (line.startsWith('## ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: Text(
              line.substring(3),
              style: TextStyle(
                color: inkColor,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        );
      } else if (line.startsWith('# ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: Text(
              line.substring(2),
              style: TextStyle(
                color: inkColor,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
          ),
        );
      } else if (line.startsWith('> ')) {
        widgets.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: const Color(0x0D000000),
              border: Border(
                left: BorderSide(
                  color: NookColors.warmAmber.withValues(alpha: 0.9),
                  width: 3,
                ),
              ),
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
                bottomRight: Radius.circular(8),
              ),
            ),
            child: Text(
              line.substring(2),
              style: TextStyle(
                color: mutedColor,
                fontSize: 14.5,
                height: 1.6,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        );
      } else if (line.startsWith('- [ ] ') || line.startsWith('- [x] ')) {
        final checked = line.startsWith('- [x] ');
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: 8),
                  child: Icon(
                    checked
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: checked ? NookColors.listeningTeal : mutedColor,
                  ),
                ),
                Expanded(
                  child: Text(
                    line.substring(6),
                    style: TextStyle(
                      color: inkColor,
                      fontSize: 15,
                      height: 1.55,
                      decoration: checked ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 10),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: NookColors.warmAmber,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    line.substring(2),
                    style: TextStyle(
                      color: inkColor,
                      fontSize: 15,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              line,
              style: TextStyle(color: inkColor, fontSize: 15.5, height: 1.7),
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
