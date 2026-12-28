import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart' as rive;

import '../../domain/models/avatar_models.dart';
import '../theme/nook_theme.dart';

/// Avatar B: Cute Companion Pet ("Nook").
/// Automatically loads `assets/rive/nook_pet.riv` via `rive 0.15` when a designer
/// exports the Rive state machine asset; otherwise renders the built-in 60fps
/// articulated vector companion with full 6-state & lip-sync expressiveness.
class CutePetAvatar extends StatefulWidget {
  const CutePetAvatar({super.key, required this.snapshot, this.onTap});

  final AvatarRenderSnapshot snapshot;
  final VoidCallback? onTap;

  @override
  State<CutePetAvatar> createState() => _CutePetAvatarState();
}

class _CutePetAvatarState extends State<CutePetAvatar>
    with SingleTickerProviderStateMixin {
  static const String _riveAssetPath = 'assets/rive/nook_pet.riv';

  late final Ticker _ticker;
  double _elapsedSec = 0.0;
  double _smoothedAi = 0.0;
  double _smoothedUser = 0.0;
  double _happyBounce = 0.0;
  int _lastTapCount = 0;

  bool _hasRiveAsset = false;
  rive.FileLoader? _riveLoader;
  rive.RiveWidgetController? _riveController;

  @override
  void initState() {
    super.initState();
    _lastTapCount = widget.snapshot.tapPulseCount;
    _probeRiveAsset();
    _ticker = createTicker((Duration elapsed) {
      if (!mounted) return;
      final nextSec = elapsed.inMicroseconds / 1000000.0;
      setState(() {
        _elapsedSec = nextSec;
        _smoothedAi = ui.lerpDouble(
          _smoothedAi,
          widget.snapshot.aiAudioLevel,
          0.32,
        )!;
        _smoothedUser = ui.lerpDouble(
          _smoothedUser,
          widget.snapshot.userAudioLevel,
          0.25,
        )!;
        if (_happyBounce > 0.001) {
          _happyBounce = (_happyBounce - 0.035).clamp(0.0, 1.0);
        } else {
          _happyBounce = 0.0;
        }
      });
      _syncRiveInputs();
    })..start();
  }

  @override
  void didUpdateWidget(covariant CutePetAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.snapshot.tapPulseCount != _lastTapCount) {
      _lastTapCount = widget.snapshot.tapPulseCount;
      _happyBounce = 1.0;
      _fireRiveTapTrigger();
    }
  }

  Future<void> _probeRiveAsset() async {
    try {
      await rootBundle.load(_riveAssetPath);
      if (!mounted) return;
      setState(() {
        _hasRiveAsset = true;
        _riveLoader = rive.FileLoader.fromAsset(
          _riveAssetPath,
          riveFactory: rive.Factory.rive,
        );
      });
    } catch (_) {
      // No `.riv` binary bundled yet — use the articulated vector pet seamlessly.
    }
  }

  void _syncRiveInputs() {
    final vmi = _riveController?.viewModelInstance;
    if (vmi == null) return;
    vmi.number('state')?.value = widget.snapshot.state.shaderCode.toDouble();
    vmi.number('userAudioLevel')?.value = _smoothedUser;
    vmi.number('aiAudioLevel')?.value = _smoothedAi;
    vmi.boolean('isBackgroundWorking')?.value =
        widget.snapshot.isBackgroundWorking;
  }

  void _fireRiveTapTrigger() {
    _riveController?.viewModelInstance?.trigger('tapTrigger')?.trigger();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _riveLoader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasRiveAsset && _riveLoader != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() => _happyBounce = 1.0);
          _fireRiveTapTrigger();
          widget.onTap?.call();
        },
        child: rive.RiveWidgetBuilder(
          fileLoader: _riveLoader!,
          onLoaded: (rive.RiveLoaded loaded) {
            _riveController = loaded.controller;
            _syncRiveInputs();
          },
          builder: (BuildContext context, rive.RiveState state) {
            return switch (state) {
              rive.RiveLoaded() => rive.RiveWidget(
                controller: state.controller,
                fit: rive.Fit.contain,
              ),
              _ => _buildProceduralPet(),
            };
          },
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() => _happyBounce = 1.0);
        widget.onTap?.call();
      },
      child: _buildProceduralPet(),
    );
  }

  Widget _buildProceduralPet() {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _ProceduralPetPainter(
          time: _elapsedSec,
          snapshot: widget.snapshot,
          userLevel: _smoothedUser,
          aiLevel: _smoothedAi,
          happyBounce: _happyBounce,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _ProceduralPetPainter extends CustomPainter {
  _ProceduralPetPainter({
    required this.time,
    required this.snapshot,
    required this.userLevel,
    required this.aiLevel,
    required this.happyBounce,
  });

  final double time;
  final AvatarRenderSnapshot snapshot;
  final double userLevel;
  final double aiLevel;
  final double happyBounce;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final center = size.center(Offset.zero);
    final unit = math.min(size.width, size.height) * 0.31;
    final state = snapshot.state;

    // Breathing, listening lean, thinking tilt, happy tap bounce
    final breathY = math.sin(time * 2.1) * unit * 0.032;
    final bounceY = -math.sin(happyBounce * math.pi) * unit * 0.16;
    final listenScale = state == AvatarVisualState.listening
        ? 1.04 + userLevel * 0.05
        : (state == AvatarVisualState.interrupted
              ? 0.94 + (1.0 - snapshot.interruptPulse) * 0.08
              : 1.0);
    final headTilt = switch (state) {
      AvatarVisualState.thinking => 0.16 + math.sin(time * 2.4) * 0.04,
      AvatarVisualState.listening => -0.06,
      AvatarVisualState.interrupted => -0.10 * snapshot.interruptPulse,
      AvatarVisualState.speaking => math.sin(time * 4.5) * 0.035 * aiLevel,
      _ => math.sin(time * 1.1) * 0.025,
    };

    // Soft warm backdrop halo behind pet
    final haloColor = switch (state) {
      AvatarVisualState.listening => NookColors.listeningTeal,
      AvatarVisualState.thinking => NookColors.thinkingViolet,
      AvatarVisualState.speaking => NookColors.speakingCoral,
      AvatarVisualState.interrupted => NookColors.warmAmber,
      _ => NookColors.warmAmber,
    };
    final haloPaint = Paint()
      ..shader = ui.Gradient.radial(
        center + Offset(0, breathY),
        unit * 1.65,
        <Color>[
          haloColor.withValues(alpha: snapshot.isReconnecting ? 0.14 : 0.34),
          haloColor.withValues(alpha: 0.04),
          Colors.transparent,
        ],
        const <double>[0.0, 0.58, 1.0],
      );
    canvas.drawCircle(center + Offset(0, breathY), unit * 1.65, haloPaint);

    // Listening acoustic ripples
    if (state == AvatarVisualState.listening ||
        state == AvatarVisualState.interrupted) {
      final rippleRadius = unit * (1.18 + userLevel * 0.28);
      final ripplePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = NookColors.listeningTeal.withValues(
          alpha: (0.28 + userLevel * 0.55).clamp(0.0, 0.9),
        );
      canvas.drawCircle(center, rippleRadius, ripplePaint);
    }

    canvas.save();
    canvas.translate(center.dx, center.dy + breathY + bounceY);
    canvas.scale(listenScale, listenScale);

    // Wagging fluffy tail (behind body)
    final tailWag =
        math.sin(time * (happyBounce > 0.01 ? 14.0 : 3.2)) *
        (happyBounce > 0.01 ? 0.35 : 0.14);
    canvas.save();
    canvas.translate(unit * 0.62, unit * 0.45);
    canvas.rotate(tailWag);
    final tailPath = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(unit * 0.55, -unit * 0.12, unit * 0.48, -unit * 0.52)
      ..quadraticBezierTo(unit * 0.16, -unit * 0.44, -unit * 0.05, -unit * 0.10)
      ..close();
    canvas.drawPath(
      tailPath,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(unit * 0.5, -unit * 0.5),
          const <Color>[Color(0xFFF49D6E), Color(0xFFFFE6CC)],
        ),
    );
    canvas.restore();

    // Soft round body
    final bodyRect = Rect.fromCenter(
      center: Offset(0, unit * 0.52),
      width: unit * 1.18,
      height: unit * 0.96,
    );
    canvas.drawOval(
      bodyRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, unit * 0.05),
          Offset(0, unit * 1.0),
          const <Color>[Color(0xFFFFB884), Color(0xFFE97E56)],
        ),
    );
    // Cream belly patch
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, unit * 0.60),
        width: unit * 0.72,
        height: unit * 0.60,
      ),
      Paint()..color = const Color(0xFFFFF3E4),
    );

    // Articulated head group
    canvas.save();
    canvas.translate(0, -unit * 0.12);
    canvas.rotate(headTilt);

    final earPerk =
        state == AvatarVisualState.listening ||
            state == AvatarVisualState.interrupted
        ? -0.14
        : (snapshot.isReconnecting
              ? 0.25
              : (snapshot.isRestingDisconnected ? 0.15 : 0.0));

    _drawEar(canvas, unit, isLeft: true, perkAngle: earPerk);
    _drawEar(canvas, unit, isLeft: false, perkAngle: -earPerk);

    // Head base
    final headRect = Rect.fromCenter(
      center: Offset.zero,
      width: unit * 1.46,
      height: unit * 1.24,
    );
    canvas.drawOval(
      headRect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(-unit * 0.2, -unit * 0.25),
          unit * 0.95,
          const <Color>[Color(0xFFFFCE9E), Color(0xFFF39362)],
        ),
    );

    // Soft cream cheeks
    final cheekPaint = Paint()..color = const Color(0xFFFFF6EA);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-unit * 0.34, unit * 0.24),
        width: unit * 0.66,
        height: unit * 0.50,
      ),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(unit * 0.34, unit * 0.24),
        width: unit * 0.66,
        height: unit * 0.50,
      ),
      cheekPaint,
    );

    // Rosy blush
    final blushPaint = Paint()
      ..color = const Color(0xFFFF867C)
          .withValues(alpha: happyBounce > 0.1 ? 0.55 : 0.30);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-unit * 0.44, unit * 0.18),
        width: unit * 0.24,
        height: unit * 0.13,
      ),
      blushPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(unit * 0.44, unit * 0.18),
        width: unit * 0.24,
        height: unit * 0.13,
      ),
      blushPaint,
    );

    // Eyes (sleepy/closed when resting or reconnecting, happy arcs on tap, bright awake when live)
    final blinkCycle = time % 4.2;
    final isBlinking = blinkCycle > 4.02;
    _drawEyes(
      canvas,
      unit,
      isBlinking: isBlinking,
      isHappy: happyBounce > 0.2,
      isSleepy: snapshot.isReconnecting || snapshot.isRestingDisconnected,
      isSurprised: state == AvatarVisualState.interrupted,
    );

    // Cute nose
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, unit * 0.14),
        width: unit * 0.13,
        height: unit * 0.09,
      ),
      Paint()..color = const Color(0xFF3A241D),
    );

    // Mouth with real-time Lip-sync driven by aiAudioLevel
    _drawMouth(canvas, unit, state);

    canvas.restore(); // head
    canvas.restore(); // body + center

    // Thinking bubbles
    if (state == AvatarVisualState.thinking) {
      final dotColor = NookColors.thinkingViolet.withValues(alpha: 0.85);
      for (var i = 0; i < 3; i++) {
        final phase = (time * 3.0 + i * 0.6);
        final dy = math.sin(phase) * 5.0;
        canvas.drawCircle(
          center +
              Offset(unit * (0.72 + i * 0.18), -unit * (0.75 + i * 0.14) + dy),
          4.0 + i * 2.2,
          Paint()..color = dotColor,
        );
      }
    }

    // BackgroundWorking floating notebook + quill indicator
    if (snapshot.isBackgroundWorking ||
        state == AvatarVisualState.backgroundWorking) {
      final floatY = math.sin(time * 2.6) * 6.0;
      final badgeCenter = center + Offset(unit * 0.92, -unit * 0.65 + floatY);
      canvas.drawCircle(
        badgeCenter,
        20,
        Paint()..color = NookColors.surfaceElevated.withValues(alpha: 0.92),
      );
      canvas.drawCircle(
        badgeCenter,
        20,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = NookColors.warmAmber,
      );
      // Mini notebook icon strokes
      final bookRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: badgeCenter, width: 16, height: 18),
        const Radius.circular(3),
      );
      canvas.drawRRect(bookRect, Paint()..color = NookColors.warmAmber);
      final linePaint = Paint()
        ..color = NookColors.surfaceCard
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        badgeCenter + const Offset(-4, -3),
        badgeCenter + const Offset(4, -3),
        linePaint,
      );
      canvas.drawLine(
        badgeCenter + const Offset(-4, 2),
        badgeCenter + const Offset(3, 2),
        linePaint,
      );
    }
  }

  void _drawEar(
    Canvas canvas,
    double unit, {
    required bool isLeft,
    required double perkAngle,
  }) {
    final sign = isLeft ? -1.0 : 1.0;
    canvas.save();
    canvas.translate(sign * unit * 0.45, -unit * 0.44);
    canvas.rotate(sign * (0.34 + perkAngle));

    final outerPath = Path()
      ..moveTo(-unit * 0.22, unit * 0.18)
      ..quadraticBezierTo(0, -unit * 0.48, unit * 0.22, unit * 0.18)
      ..close();
    canvas.drawPath(outerPath, Paint()..color = const Color(0xFFEC8453));

    final innerPath = Path()
      ..moveTo(-unit * 0.12, unit * 0.12)
      ..quadraticBezierTo(0, -unit * 0.28, unit * 0.12, unit * 0.12)
      ..close();
    canvas.drawPath(innerPath, Paint()..color = const Color(0xFFFFD8C2));
    canvas.restore();
  }

  void _drawEyes(
    Canvas canvas,
    double unit, {
    required bool isBlinking,
    required bool isHappy,
    required bool isSleepy,
    required bool isSurprised,
  }) {
    final eyePaint = Paint()
      ..color = const Color(0xFF281A16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.055
      ..strokeCap = StrokeCap.round;

    for (final sign in const <double>[-1.0, 1.0]) {
      final pos = Offset(sign * unit * 0.29, -unit * 0.04);
      if (isHappy) {
        final arcRect = Rect.fromCenter(
          center: pos + Offset(0, unit * 0.04),
          width: unit * 0.22,
          height: unit * 0.16,
        );
        canvas.drawArc(arcRect, math.pi, math.pi, false, eyePaint);
      } else if (isBlinking || isSleepy) {
        canvas.drawLine(
          pos + Offset(-unit * 0.10, 0),
          pos + Offset(unit * 0.10, 0),
          eyePaint,
        );
      } else {
        final r = unit * (isSurprised ? 0.115 : 0.095);
        canvas.drawCircle(pos, r, Paint()..color = const Color(0xFF281A16));
        canvas.drawCircle(
          pos + Offset(-r * 0.30, -r * 0.32),
          r * 0.34,
          Paint()..color = Colors.white,
        );
      }
    }
  }

  void _drawMouth(Canvas canvas, double unit, AvatarVisualState state) {
    final mouthCenter = Offset(0, unit * 0.27);
    if (state == AvatarVisualState.speaking && aiLevel > 0.05) {
      final openH = unit * (0.07 + aiLevel * 0.20);
      final openW = unit * (0.16 + aiLevel * 0.08);
      canvas.drawOval(
        Rect.fromCenter(center: mouthCenter, width: openW, height: openH),
        Paint()..color = const Color(0xFF7B2C2C),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: mouthCenter + Offset(0, openH * 0.22),
          width: openW * 0.62,
          height: openH * 0.45,
        ),
        Paint()..color = const Color(0xFFF37B84),
      );
    } else {
      final smilePaint = Paint()
        ..color = const Color(0xFF3A241D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit * 0.042
        ..strokeCap = StrokeCap.round;
      final path = Path()
        ..moveTo(-unit * 0.11, mouthCenter.dy - unit * 0.02)
        ..quadraticBezierTo(
          -unit * 0.04,
          mouthCenter.dy + unit * 0.07,
          0,
          mouthCenter.dy,
        )
        ..quadraticBezierTo(
          unit * 0.04,
          mouthCenter.dy + unit * 0.07,
          unit * 0.11,
          mouthCenter.dy - unit * 0.02,
        );
      canvas.drawPath(path, smilePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ProceduralPetPainter oldDelegate) => true;
}
