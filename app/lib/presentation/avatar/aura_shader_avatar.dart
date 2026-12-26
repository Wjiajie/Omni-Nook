import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/avatar_models.dart';
import '../theme/nook_theme.dart';

/// Avatar A: Organic Fluid Aura rendered by Impeller GLSL FragmentProgram
/// (`shaders/aura_orb.frag`), with a smooth Canvas fallback for headless tests.
class AuraShaderAvatar extends StatefulWidget {
  const AuraShaderAvatar({super.key, required this.snapshot, this.onTap});

  final AvatarRenderSnapshot snapshot;
  final VoidCallback? onTap;

  @override
  State<AuraShaderAvatar> createState() => _AuraShaderAvatarState();
}

class _AuraShaderAvatarState extends State<AuraShaderAvatar>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  ui.FragmentProgram? _program;
  double _elapsedSec = 0.0;
  double _smoothedUser = 0.0;
  double _smoothedAi = 0.0;

  @override
  void initState() {
    super.initState();
    _loadShader();
    _ticker = createTicker((Duration elapsed) {
      if (!mounted) return;
      setState(() {
        _elapsedSec = elapsed.inMicroseconds / 1000000.0;
        _smoothedUser = ui.lerpDouble(
          _smoothedUser,
          widget.snapshot.userAudioLevel,
          0.22,
        )!;
        _smoothedAi = ui.lerpDouble(
          _smoothedAi,
          widget.snapshot.aiAudioLevel,
          0.26,
        )!;
      });
    })..start();
  }

  Future<void> _loadShader() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/aura_orb.frag',
      );
      if (mounted) {
        setState(() {
          _program = program;
        });
      }
    } catch (_) {
      // Fallback CustomPainter handles environments without compiled runtime shaders.
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _AuraPainter(
            program: _program,
            time: _elapsedSec,
            snapshot: widget.snapshot,
            userLevel: _smoothedUser,
            aiLevel: _smoothedAi,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _AuraPainter extends CustomPainter {
  _AuraPainter({
    required this.program,
    required this.time,
    required this.snapshot,
    required this.userLevel,
    required this.aiLevel,
  });

  final ui.FragmentProgram? program;
  final double time;
  final AvatarRenderSnapshot snapshot;
  final double userLevel;
  final double aiLevel;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final activeProgram = program;
    if (activeProgram != null) {
      final shader = activeProgram.fragmentShader()
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, time)
        ..setFloat(3, snapshot.state.shaderCode.toDouble())
        ..setFloat(4, userLevel)
        ..setFloat(5, aiLevel)
        ..setFloat(6, snapshot.interruptPulse)
        ..setFloat(7, snapshot.isBackgroundWorking ? 1.0 : 0.0);

      final paint = Paint()..shader = shader;
      if (snapshot.isReconnecting) {
        paint.colorFilter = const ColorFilter.mode(
          Color(0x99354259),
          BlendMode.saturation,
        );
      }
      canvas.drawRect(Offset.zero & size, paint);
      return;
    }

    // High-craft fallback painter for headless widget tests / non-shader targets
    final center = size.center(Offset.zero);
    final minDim = math.min(size.width, size.height);
    final breath = math.sin(time * 1.8) * 0.03;
    final radius =
        minDim *
        (0.27 +
            breath +
            aiLevel * 0.08 +
            userLevel * 0.04 -
            snapshot.interruptPulse * 0.06);

    final (Color primary, Color secondary) = switch (snapshot.state) {
      AvatarVisualState.idle => (
        NookColors.listeningTeal,
        NookColors.warmAmber,
      ),
      AvatarVisualState.listening => (
        NookColors.listeningTeal,
        const Color(0xFF5A98FF),
      ),
      AvatarVisualState.thinking => (
        NookColors.thinkingViolet,
        NookColors.listeningTeal,
      ),
      AvatarVisualState.speaking => (
        NookColors.speakingCoral,
        NookColors.warmAmber,
      ),
      AvatarVisualState.interrupted => (
        NookColors.warmAmber,
        NookColors.listeningTeal,
      ),
      AvatarVisualState.backgroundWorking => (
        NookColors.listeningTeal,
        NookColors.warmAmber,
      ),
    };

    final outerGlow = Paint()
      ..shader = ui.Gradient.radial(
        center,
        radius * 1.7,
        <Color>[
          primary.withValues(alpha: snapshot.isReconnecting ? 0.25 : 0.55),
          secondary.withValues(alpha: 0.12),
          Colors.transparent,
        ],
        const <double>[0.0, 0.55, 1.0],
      );
    canvas.drawCircle(center, radius * 1.7, outerGlow);

    final orbPaint = Paint()
      ..shader = ui.Gradient.linear(
        center - Offset(radius, radius),
        center + Offset(radius, radius),
        <Color>[primary, secondary],
      );
    canvas.drawCircle(center, radius, orbPaint);

    if (snapshot.state == AvatarVisualState.listening ||
        snapshot.state == AvatarVisualState.interrupted) {
      final ripplePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = primary.withValues(alpha: 0.35 + userLevel * 0.45);
      canvas.drawCircle(center, radius * (1.16 + userLevel * 0.2), ripplePaint);
    }

    if (snapshot.isBackgroundWorking ||
        snapshot.state == AvatarVisualState.backgroundWorking) {
      final orbitR = radius * 1.48;
      final orbitPos = Offset(
        center.dx + math.cos(time * 1.2) * orbitR,
        center.dy + math.sin(time * 1.2) * orbitR,
      );
      canvas.drawCircle(
        orbitPos,
        6.5,
        Paint()..color = const Color(0xFFFFE194),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AuraPainter oldDelegate) => true;
}
