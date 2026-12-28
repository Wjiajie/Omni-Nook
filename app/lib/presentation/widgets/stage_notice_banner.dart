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
    final palette = context.nookPalette;
    final (IconData icon, Color accent) = switch (notice.type) {
      StageNoticeType.noteReady => (
        Icons.auto_stories_rounded,
        palette.accentWarm,
      ),
      StageNoticeType.scrapbookMoment => (
        Icons.photo_camera_back_rounded,
        palette.accentWarm,
      ),
      StageNoticeType.scheduleProposal => (
        Icons.battery_charging_full_rounded,
        palette.accentPrimary,
      ),
      StageNoticeType.memoryUpdated => (
        Icons.psychology_alt_rounded,
        palette.accentViolet,
      ),
      StageNoticeType.reconnecting => (
        Icons.wifi_tethering_error_rounded,
        palette.isDark ? const Color(0xFFF3C969) : const Color(0xFFB56E08),
      ),
      StageNoticeType.error => (Icons.error_outline_rounded, palette.danger),
      StageNoticeType.info => (
        Icons.auto_awesome_rounded,
        palette.accentPrimary,
      ),
    };

    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: palette.surfaceElevated.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: 0.55)),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: palette.notebookShadow,
              blurRadius: 18,
              offset: const Offset(0, 8),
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
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notice.subtitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: palette.textSecondary,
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
                child: Text(
                  notice.actionLabel!,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
            IconButton(
              onPressed: onDismiss,
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: palette.textMuted,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
