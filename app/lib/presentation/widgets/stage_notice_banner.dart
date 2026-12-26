import 'package:material_ui/material_ui.dart';

import '../../domain/models/call_models.dart';
import '../theme/nook_theme.dart';

class StageNoticeBanner extends StatelessWidget {
  const StageNoticeBanner({
    super.key,
    required this.notice,
    required this.onDismiss,
    this.onAction,
  });

  final StageCardNotice notice;
  final VoidCallback onDismiss;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color accent) = switch (notice.type) {
      StageNoticeType.noteReady => (
        Icons.auto_stories_rounded,
        NookColors.warmAmber,
      ),
      StageNoticeType.reconnecting => (
        Icons.wifi_tethering_error_rounded,
        const Color(0xFFF3C969),
      ),
      StageNoticeType.error => (
        Icons.error_outline_rounded,
        NookColors.dangerRed,
      ),
      StageNoticeType.info => (
        Icons.auto_awesome_rounded,
        NookColors.listeningTeal,
      ),
    };

    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: NookColors.surfaceElevated.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x4D000000),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: accent, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    notice.title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notice.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                ],
              ),
            ),
            if (notice.actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(width: 8),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 34),
                ),
                child: Text(notice.actionLabel!),
              ),
            ],
            IconButton(
              onPressed: onDismiss,
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: Colors.white.withValues(alpha: 0.55),
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
