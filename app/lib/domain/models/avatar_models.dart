import 'package:flutter/foundation.dart';

/// Supported virtual companion skins in Phase 1 MVP.
enum AvatarSkinType {
  aura('aura', '流动光晕'),
  pet('pet', '可爱小动物');

  const AvatarSkinType(this.id, this.displayName);

  final String id;
  final String displayName;

  static AvatarSkinType fromId(String? id) {
    return AvatarSkinType.values.firstWhere(
      (e) => e.id == id,
      orElse: () => AvatarSkinType.aura,
    );
  }
}

/// Unified 6-state contract shared by GLSL Aura Shader and Rive Pet State Machine.
/// Matches `docs/03-ui-ux-design.md` §4.
enum AvatarVisualState {
  idle(0, '空闲陪伴'),
  listening(1, '专注倾听'),
  thinking(2, '思考中'),
  speaking(3, '正在回应'),
  interrupted(4, '已收音打断'),
  backgroundWorking(5, '后台整理笔记');

  const AvatarVisualState(this.shaderCode, this.label);

  final int shaderCode;
  final String label;
}

/// High-frequency (60Hz) immutable snapshot passed to [AvatarStage].
@immutable
class AvatarRenderSnapshot {
  const AvatarRenderSnapshot({
    this.state = AvatarVisualState.idle,
    this.userAudioLevel = 0.0,
    this.aiAudioLevel = 0.0,
    this.isBackgroundWorking = false,
    this.isReconnecting = false,
    this.tapPulseCount = 0,
    this.interruptPulse = 0.0,
  });

  final AvatarVisualState state;
  final double userAudioLevel;
  final double aiAudioLevel;
  final bool isBackgroundWorking;
  final bool isReconnecting;
  final int tapPulseCount;
  final double interruptPulse;

  AvatarRenderSnapshot copyWith({
    AvatarVisualState? state,
    double? userAudioLevel,
    double? aiAudioLevel,
    bool? isBackgroundWorking,
    bool? isReconnecting,
    int? tapPulseCount,
    double? interruptPulse,
  }) {
    return AvatarRenderSnapshot(
      state: state ?? this.state,
      userAudioLevel: (userAudioLevel ?? this.userAudioLevel).clamp(0.0, 1.0),
      aiAudioLevel: (aiAudioLevel ?? this.aiAudioLevel).clamp(0.0, 1.0),
      isBackgroundWorking: isBackgroundWorking ?? this.isBackgroundWorking,
      isReconnecting: isReconnecting ?? this.isReconnecting,
      tapPulseCount: tapPulseCount ?? this.tapPulseCount,
      interruptPulse: (interruptPulse ?? this.interruptPulse).clamp(0.0, 1.0),
    );
  }
}
