import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/avatar_models.dart';
import '../../domain/models/call_models.dart';
import '../avatar/avatar_stage.dart';
import '../providers/app_providers.dart';
import '../theme/nook_theme.dart';
import '../widgets/api_key_guide_sheet.dart';
import '../widgets/camera_pip_overlay.dart';
import '../widgets/stage_notice_banner.dart';
import '../widgets/transcript_drawer.dart';
import 'daily_notes_page.dart';
import 'settings_page.dart';

/// Page 1: Voice-First Stage Home (`docs/03-ui-ux-design.md` §3).
class StagePage extends ConsumerWidget {
  const StagePage({super.key});

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _openNotes(BuildContext context, WidgetRef ref) {
    ref.read(stageControllerProvider.notifier).markNotesViewed();
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const DailyNotesPage()));
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
  }

  void _openTranscriptDrawer(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Consumer(
        builder: (BuildContext sheetContext, WidgetRef sheetRef, _) {
          final stage = sheetRef.watch(stageControllerProvider);
          final controller = sheetRef.read(stageControllerProvider.notifier);
          return TranscriptDrawer(
            entries: stage.transcript,
            isCallActive: stage.isCallActive,
            onSendText: controller.sendTextInput,
            onTriggerBargeIn: controller.triggerBargeIn,
          );
        },
      ),
    );
  }

  void _onPressPrimaryCall(BuildContext context, WidgetRef ref) {
    final stage = ref.read(stageControllerProvider);
    final controller = ref.read(stageControllerProvider.notifier);
    if (stage.isCallActive) {
      controller.hangUp();
      return;
    }

    if (controller.needsApiKeyGuide) {
      final activeProvider = ref
          .read(settingsControllerProvider)
          .activeRealtimeConfig
          .descriptor;
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext sheetContext) => ApiKeyGuideSheet(
          provider: activeProvider,
          onGoToSettings: () {
            Navigator.of(sheetContext).pop();
            _openSettings(context);
          },
        ),
      );
      return;
    }

    controller.startCall();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.nookPalette;
    final stage = ref.watch(stageControllerProvider);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(stageControllerProvider.notifier);
    final providerDesc = settings.activeRealtimeConfig.descriptor;

    return Scaffold(
      body: GestureDetector(
        onHorizontalDragEnd: (DragEndDetails details) {
          if ((details.primaryVelocity ?? 0) > 420) {
            _openNotes(context, ref);
          }
        },
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                palette.stageBgTop,
                palette.stageBgMid,
                palette.stageBgBottom,
              ],
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: <Widget>[
                Column(
                  children: <Widget>[
                    // ── Minimal Transparent Top Bar ─────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                      child: Row(
                        children: <Widget>[
                          _TopGlassButton(
                            key: const Key('stage_notes_btn'),
                            icon: Icons.auto_stories_outlined,
                            label: '每日笔记',
                            showBadgeDot: stage.hasUnreadNote,
                            onTap: () => _openNotes(context, ref),
                          ),
                          const Spacer(),
                          _AvatarSwitchPill(
                            key: const Key('stage_avatar_switch_btn'),
                            activeSkin: stage.activeAvatar,
                            onTap: controller.toggleAvatarSkin,
                          ),
                          const SizedBox(width: 8),
                          _TopGlassButton(
                            key: const Key('stage_settings_btn'),
                            icon: Icons.tune_rounded,
                            tooltip: '设置',
                            onTap: () => _openSettings(context),
                          ),
                        ],
                      ),
                    ),

                    // ── Subtle Call Status, Provider & Audio Route Chip ─────
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: _CallStatusPill(
                        stage: stage,
                        providerShortName: providerDesc.shortName,
                        onToggleSpeaker: stage.isCallActive
                            ? controller.toggleSpeakerphone
                            : null,
                      ),
                    ),

                    // ── Central Companion Stage (65% Viewport Focus) ────────
                    Expanded(
                      flex: 65,
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: AvatarStage(
                            skin: stage.activeAvatar,
                            snapshot: stage.avatarSnapshot,
                            onTapAvatar: () {
                              if (stage.avatarSnapshot.state ==
                                  AvatarVisualState.speaking) {
                                controller.triggerBargeIn();
                              } else {
                                controller.tapAvatarInteraction();
                              }
                            },
                          ),
                        ),
                      ),
                    ),

                    // ── Optional 1~2 Line Fading Live Subtitle ──────────────
                    SizedBox(
                      height: 62,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child:
                              settings.showLiveSubtitle &&
                                  stage.liveSubtitle.isNotEmpty
                              ? Center(
                                  key: ValueKey<String>(stage.liveSubtitle),
                                  child: Text(
                                    stage.liveSubtitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 15,
                                      height: 1.45,
                                      fontWeight: FontWeight.w500,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                )
                              : Center(
                                  key: const ValueKey<String>('stage_hint'),
                                  child: Text(
                                    stage.isCallActive
                                        ? (stage.avatarSnapshot.state ==
                                                  AvatarVisualState.speaking
                                              ? '轻点形象或随时开口即可打断'
                                              : (!stage.aecHardwareActive
                                                    ? '音频采集未就绪，请挂断重试'
                                                    : '已接通，直接说话即可 · 硬件 AEC 已开启'
                                                          '${settings.enableSilenceGate && stage.silenceSavingsPercent > 0 ? " · 静音省流 ${stage.silenceSavingsPercent}%" : ""}'))
                                        : '当前引擎：${providerDesc.displayName} · 按下拨通开始聊天',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),

                    // ── Bottom Phone Control Dock (Single-Hand Thumb Zone) ──
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: <Widget>[
                          _DockSecondaryButton(
                            key: const Key('stage_mute_btn'),
                            icon: stage.isMuted
                                ? Icons.mic_off_rounded
                                : Icons.mic_rounded,
                            label: stage.isMuted ? '已静音' : '静音',
                            active: stage.isMuted,
                            enabled: stage.isCallActive,
                            onTap: controller.toggleMute,
                          ),
                          _PrimaryCallButton(
                            key: const Key('stage_call_btn'),
                            isCallActive: stage.isCallActive,
                            isConnecting:
                                stage.connectionState ==
                                CallConnectionState.connecting,
                            durationLabel: stage.isCallActive
                                ? _formatDuration(stage.callDurationSec)
                                : '拨通',
                            onTap: () => _onPressPrimaryCall(context, ref),
                          ),
                          _DockSecondaryButton(
                            key: const Key('stage_camera_btn'),
                            icon: stage.isCameraEnabled
                                ? Icons.videocam_rounded
                                : Icons.videocam_off_outlined,
                            label: stage.isCameraEnabled ? '镜头开' : '摄像头',
                            active: stage.isCameraEnabled,
                            enabled: true,
                            onTap: controller.toggleCamera,
                          ),
                        ],
                      ),
                    ),

                    // ── Subtle Pull-Up Handle for Secondary Text Drawer ─────
                    GestureDetector(
                      key: const Key('stage_drawer_handle'),
                      onTap: () => _openTranscriptDrawer(context, ref),
                      onVerticalDragEnd: (DragEndDetails details) {
                        if ((details.primaryVelocity ?? 0) < -180) {
                          _openTranscriptDrawer(context, ref);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 38,
                              height: 4,
                              decoration: BoxDecoration(
                                color: palette.textMuted.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '上拉或轻点打开字幕与文字辅助抽屉',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                // ── Floating Draggable Camera PIP ──────────────────────────
                if (stage.isCameraEnabled)
                  CameraPipOverlay(
                    controller: controller.cameraController,
                    onFlipCamera: controller.flipCamera,
                    onFocusCapture: controller.requestHighDetailCameraFrame,
                    onClose: controller.toggleCamera,
                  ),

                // ── Non-Intrusive Top Card Notice (Note Ready / Reconnect) ──
                if (stage.activeNotice != null)
                  Positioned(
                    top: 66,
                    left: 0,
                    right: 0,
                    child: StageNoticeBanner(
                      notice: stage.activeNotice!,
                      onDismiss: controller.dismissNotice,
                      onAction:
                          stage.activeNotice!.type == StageNoticeType.noteReady
                          ? () {
                              controller.dismissNotice();
                              _openNotes(context, ref);
                            }
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopGlassButton extends StatelessWidget {
  const _TopGlassButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.label,
    this.tooltip,
    this.showBadgeDot = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final String? tooltip;
  final bool showBadgeDot;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final child = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: label != null ? 13 : 10,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: palette.glassSurface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Icon(icon, size: 19, color: palette.textPrimary),
                if (showBadgeDot)
                  Positioned(
                    right: -3,
                    top: -3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: palette.accentWarm,
                        shape: BoxShape.circle,
                        boxShadow: <BoxShadow>[
                          BoxShadow(color: palette.accentWarm, blurRadius: 6),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (label != null) ...<Widget>[
              const SizedBox(width: 6),
              Text(
                label!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: child) : child;
  }
}

class _AvatarSwitchPill extends StatelessWidget {
  const _AvatarSwitchPill({
    super.key,
    required this.activeSkin,
    required this.onTap,
  });

  final AvatarSkinType activeSkin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final isAura = activeSkin == AvatarSkinType.aura;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: palette.glassSurface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isAura ? Icons.blur_on_rounded : Icons.pets_rounded,
              size: 17,
              color: isAura ? palette.accentPrimary : palette.accentWarm,
            ),
            const SizedBox(width: 6),
            Text(
              activeSkin.displayName,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallStatusPill extends StatelessWidget {
  const _CallStatusPill({
    required this.stage,
    required this.providerShortName,
    this.onToggleSpeaker,
  });

  final StageUiState stage;
  final String providerShortName;
  final VoidCallback? onToggleSpeaker;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final dotColor = switch (stage.avatarSnapshot.state) {
      AvatarVisualState.listening => palette.accentPrimary,
      AvatarVisualState.thinking => palette.accentViolet,
      AvatarVisualState.speaking => palette.accentCoral,
      AvatarVisualState.interrupted => palette.accentWarm,
      AvatarVisualState.backgroundWorking => palette.accentWarm,
      AvatarVisualState.idle => palette.textMuted,
    };

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: palette.glassSurface,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                stage.isCallActive
                    ? '${stage.avatarSnapshot.state.label} · $providerShortName'
                    : (stage.avatarSnapshot.isBackgroundWorking
                          ? '后台整理每日笔记中…'
                          : 'Omni-Nook · $providerShortName'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
        ),
        if (stage.isCallActive) ...<Widget>[
          const SizedBox(width: 8),
          InkWell(
            onTap: onToggleSpeaker,
            borderRadius: BorderRadius.circular(99),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.glassSurface,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    stage.isSpeakerphone
                        ? Icons.volume_up_rounded
                        : Icons.hearing_rounded,
                    size: 14,
                    color: palette.textPrimary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    stage.audioRoute.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PrimaryCallButton extends StatelessWidget {
  const _PrimaryCallButton({
    super.key,
    required this.isCallActive,
    required this.isConnecting,
    required this.durationLabel,
    required this.onTap,
  });

  final bool isCallActive;
  final bool isConnecting;
  final String durationLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final bgColor = isCallActive ? palette.danger : palette.accentPrimary;
    final fgColor = isCallActive ? Colors.white : palette.onAccentPrimary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: bgColor.withValues(alpha: 0.36),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: isConnecting
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: fgColor,
                    ),
                  )
                : Icon(
                    isCallActive ? Icons.call_end_rounded : Icons.call_rounded,
                    size: 32,
                    color: fgColor,
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          durationLabel,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _DockSecondaryButton extends StatelessWidget {
  const _DockSecondaryButton({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final bg = active
        ? palette.accentWarm.withValues(alpha: palette.isDark ? 0.24 : 0.16)
        : palette.glassSurface;
    final border = active ? palette.accentWarm : palette.borderSubtle;
    final fg = active
        ? palette.accentWarm
        : (enabled ? palette.textPrimary : palette.textMuted);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(99),
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: border),
            ),
            child: Icon(icon, size: 24, color: fg),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: enabled ? palette.textSecondary : palette.textMuted,
          ),
        ),
      ],
    );
  }
}
