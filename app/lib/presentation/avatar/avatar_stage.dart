import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/models/avatar_models.dart';
import '../../domain/models/call_models.dart';
import '../theme/nook_theme.dart';
import 'aura_shader_avatar.dart';
import 'cute_pet_avatar.dart';

/// Unified AvatarStage container decoupling presence/dialogue logic from skins,
/// wrapped with unmistakable presence halos & gesture affordances:
/// - Resting / Disconnected: calm dimmed dashed halo + subtle sleeping cue
/// - Locally Sensing (0 cloud cost): gentle cyan radar pulse halo
/// - Active Dialogue: vibrant emerald/coral animated voice halo
/// - Auto-Closing Countdown: amber sweeping arc showing imminent auto-disconnect
/// - Long-Press Hold Charge: warm glowing ring while activating Smart Mode
class AvatarStage extends StatefulWidget {
  const AvatarStage({
    super.key,
    required this.skin,
    required this.snapshot,
    this.onTapAvatar,
    this.onLongPressStart,
    this.onLongPressEnd,
  });

  final AvatarSkinType skin;
  final AvatarRenderSnapshot snapshot;
  final VoidCallback? onTapAvatar;
  final VoidCallback? onLongPressStart;
  final VoidCallback? onLongPressEnd;

  @override
  State<AvatarStage> createState() => _AvatarStageState();
}

class _AvatarStageState extends State<AvatarStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final snap = widget.snapshot;

    return GestureDetector(
      key: const Key('avatar_gesture_surface'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTapAvatar,
      onLongPressStart: (_) => widget.onLongPressStart?.call(),
      onLongPressEnd: (_) => widget.onLongPressEnd?.call(),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (BuildContext context, _) {
              return CustomPaint(
                painter: _PresenceHaloPainter(
                  phase: snap.presencePhase,
                  mode: snap.presenceMode,
                  visualState: snap.state,
                  pulse: _pulseCtrl.value,
                  audioEnergy: math.max(snap.userAudioLevel, snap.aiAudioLevel),
                  autoCloseProgress: snap.autoCloseProgress,
                  longPressProgress: snap.longPressHoldProgress,
                  palette: palette,
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 280),
              opacity: snap.isRestingDisconnected ? 0.78 : 1.0,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 360),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: switch (widget.skin) {
                  AvatarSkinType.aura => AuraShaderAvatar(
                    key: const ValueKey<String>('avatar_skin_aura'),
                    snapshot: snap,
                  ),
                  AvatarSkinType.pet => CutePetAvatar(
                    key: const ValueKey<String>('avatar_skin_pet'),
                    snapshot: snap,
                  ),
                },
              ),
            ),
          ),
          // Unmistakable floating sleepy zZz badge when disconnected / resting
          if (snap.isRestingDisconnected)
            Positioned(
              top: 26,
              right: 34,
              child: AnimatedBuilder(
                animation: _pulseCtrl,
                builder: (BuildContext context, _) {
                  final bob = math.sin(_pulseCtrl.value * math.pi * 2) * 4.0;
                  return Transform.translate(
                    offset: Offset(0, bob),
                    child: Container(
                      key: const Key('avatar_sleeping_zzz_badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: palette.glassSurface,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: palette.borderSubtle),
                      ),
                      child: Text(
                        'zZz 小憩中',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PresenceHaloPainter extends CustomPainter {
  _PresenceHaloPainter({
    required this.phase,
    required this.mode,
    required this.visualState,
    required this.pulse,
    required this.audioEnergy,
    required this.autoCloseProgress,
    required this.longPressProgress,
    required this.palette,
  });

  final PresencePhase phase;
  final PresenceMode mode;
  final AvatarVisualState visualState;
  final double pulse;
  final double audioEnergy;
  final double autoCloseProgress;
  final double longPressProgress;
  final NookPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final baseR = math.min(size.width, size.height) * 0.43;

    if (phase == PresencePhase.disconnected || phase == PresencePhase.error) {
      // Muted dashed outer ring signaling disconnected / 0-cost rest state
      final dashPaint = Paint()
        ..color =
            (phase == PresencePhase.error ? palette.danger : palette.textMuted)
                .withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      const dashCount = 36;
      const sweep = (math.pi * 2) / dashCount;
      for (var i = 0; i < dashCount; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: baseR),
          i * sweep,
          sweep * 0.48,
          false,
          dashPaint,
        );
      }
    } else if (phase == PresencePhase.sensingLocal) {
      // Soft cyan expanding radar wave for local VAD (0 cloud cost)
      final waveR = baseR * (0.94 + pulse * 0.14);
      final waveAlpha = (1.0 - pulse) * 0.55;
      canvas.drawCircle(
        center,
        waveR,
        Paint()
          ..color = palette.accentPrimary.withValues(alpha: waveAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      canvas.drawCircle(
        center,
        baseR,
        Paint()
          ..color = palette.accentPrimary.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    } else {
      // Active dialogue / connecting / auto-closing vibrant live ring
      final ringColor = switch (visualState) {
        AvatarVisualState.speaking => palette.accentCoral,
        AvatarVisualState.thinking => palette.accentViolet,
        _ =>
          mode == PresenceMode.smartAutoEnd
              ? palette.accentWarm
              : palette.accentPrimary,
      };
      final breathe = math.sin(pulse * math.pi * 2) * 3.5 + audioEnergy * 10.0;
      canvas.drawCircle(
        center,
        baseR + breathe,
        Paint()
          ..color = ringColor.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10.0,
      );
      canvas.drawCircle(
        center,
        baseR + breathe * 0.5,
        Paint()
          ..color = ringColor.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0,
      );
    }

    // Sweeping countdown arc when smart auto-end is about to disconnect
    if (phase == PresencePhase.autoClosing && autoCloseProgress > 0.001) {
      final remaining = (1.0 - autoCloseProgress).clamp(0.0, 1.0);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: baseR + 6),
        -math.pi / 2,
        math.pi * 2 * remaining,
        false,
        Paint()
          ..color = palette.accentWarm
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4.5,
      );
    }

    // Warm charging ring while user is holding long-press on the pet's head
    if (longPressProgress > 0.01) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: baseR + 10),
        -math.pi / 2,
        math.pi * 2 * longPressProgress,
        false,
        Paint()
          ..color = palette.accentWarm
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PresenceHaloPainter oldDelegate) => true;
}
