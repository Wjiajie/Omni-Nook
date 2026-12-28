import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/avatar_models.dart';
import '../../domain/models/call_models.dart';
import '../../plugins/memory/memory_soul_page.dart';
import '../../plugins/memory/memory_soul_plugin.dart';
import '../../plugins/schedule/energy_schedule_page.dart';
import '../../plugins/schedule/energy_schedule_plugin.dart';
import '../../plugins/scrapbook/scrapbook_plugin.dart';
import '../avatar/avatar_stage.dart';
import '../providers/app_providers.dart';
import '../theme/nook_theme.dart';
import '../widgets/api_key_guide_sheet.dart';
import '../widgets/camera_pip_overlay.dart';
import '../widgets/plugin_hub_sheet.dart';
import '../widgets/stage_notice_banner.dart';
import '../widgets/transcript_drawer.dart';
import 'daily_notes_page.dart';
import 'settings_page.dart';

/// Page 1: Zero-Dial Ambient Presence Stage Home.
///
/// Replaces phone-call dial/hangup UX with unmistakable dual-gesture pet presence:
/// - **Short-pet (tap)**: Starts/stops open-ended Continuous Dialogue Mode
///   (no hard 60s cap, zero silence audio frames on Gemini/Doubao).
/// - **Long-press pet (~420ms charge)**: Starts Smart Auto-End Presence Mode
///   (local VAD + 500ms pre-roll + user cadence analysis auto-disconnects when
///   turn ends so cloud billing never runs away).
class StagePage extends ConsumerStatefulWidget {
  const StagePage({super.key});

  @override
  ConsumerState<StagePage> createState() => _StagePageState();
}

class _StagePageState extends ConsumerState<StagePage> {
  Timer? _longPressTimer;
  double _holdProgress = 0.0;
  bool _longPressTriggered = false;

  @override
  void dispose() {
    _longPressTimer?.cancel();
    super.dispose();
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _openNotes() {
    ref.read(stageControllerProvider.notifier).markNotesViewed();
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const DailyNotesPage()));
  }

  void _openEnergySchedule() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const EnergySchedulePage()));
  }

  void _openMemorySoul() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MemorySoulPage()));
  }

  void _openSettings() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
  }

  void _openPluginHub() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PluginHubSheet(),
    );
  }

  void _openTranscriptDrawer() {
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

  bool _ensureApiKeyOrShowGuide() {
    final controller = ref.read(stageControllerProvider.notifier);
    if (!controller.needsApiKeyGuide) return true;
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
          _openSettings();
        },
      ),
    );
    return false;
  }

  /// Short-pet (Tap):
  /// - When resting/disconnected -> enters Continuous Dialogue Mode
  /// - When AI is speaking -> instant `<150ms` barge-in
  /// - When already listening/idle in dialogue -> playful tap interaction
  void _onShortPetAvatar() {
    final stage = ref.read(stageControllerProvider);
    final controller = ref.read(stageControllerProvider.notifier);
    HapticFeedback.lightImpact();

    if (!stage.isPresenceEngaged) {
      if (_ensureApiKeyOrShowGuide()) {
        unawaited(controller.startContinuousDialogue());
      }
      return;
    }

    if (stage.avatarSnapshot.state == AvatarVisualState.speaking) {
      unawaited(controller.triggerBargeIn());
    } else {
      controller.tapAvatarInteraction();
    }
  }

  /// Long-press continuous petting -> charges warm halo & launches Smart Auto-End Mode.
  void _onLongPetStart() {
    final controller = ref.read(stageControllerProvider.notifier);
    _longPressTriggered = false;
    _holdProgress = 0.12;
    controller.setLongPressHoldProgress(_holdProgress);
    HapticFeedback.selectionClick();

    _longPressTimer?.cancel();
    _longPressTimer = Timer.periodic(const Duration(milliseconds: 35), (
      Timer t,
    ) {
      _holdProgress = (_holdProgress + 0.14).clamp(0.0, 1.0);
      controller.setLongPressHoldProgress(_holdProgress);
      if (_holdProgress >= 1.0 && !_longPressTriggered) {
        _longPressTriggered = true;
        t.cancel();
        HapticFeedback.mediumImpact();
        controller.setLongPressHoldProgress(0.0);
        if (_ensureApiKeyOrShowGuide()) {
          unawaited(controller.startSmartAutoEndPresence());
        }
      }
    });
  }

  void _onLongPetEnd() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    if (!_longPressTriggered) {
      ref.read(stageControllerProvider.notifier).setLongPressHoldProgress(0.0);
    }
    _holdProgress = 0.0;
  }

  void _onPrimaryDockTap() {
    final stage = ref.read(stageControllerProvider);
    final controller = ref.read(stageControllerProvider.notifier);
    if (stage.isPresenceEngaged) {
      HapticFeedback.lightImpact();
      unawaited(controller.stopToResting());
      return;
    }
    if (_ensureApiKeyOrShowGuide()) {
      HapticFeedback.lightImpact();
      unawaited(controller.startContinuousDialogue());
    }
  }

  void _onPrimaryDockLongPress() {
    if (_ensureApiKeyOrShowGuide()) {
      HapticFeedback.mediumImpact();
      unawaited(
        ref.read(stageControllerProvider.notifier).startSmartAutoEndPresence(),
      );
    }
  }

  void _handleNoticeAction(StageCardNotice notice) {
    final controller = ref.read(stageControllerProvider.notifier);
    controller.dismissNotice();

    switch (notice.type) {
      case StageNoticeType.noteReady:
      case StageNoticeType.scrapbookMoment:
        _openNotes();
      case StageNoticeType.memoryUpdated:
        _openMemorySoul();
      case StageNoticeType.scheduleProposal:
        final proposalId = notice.actionPayload['proposalId'] as String?;
        if (proposalId != null) {
          unawaited(controller.approveScheduleProposal(proposalId));
        } else {
          _openEnergySchedule();
        }
      case StageNoticeType.info:
        if (notice.pluginId == EnergySchedulePlugin.pluginId) {
          _openEnergySchedule();
        }
      case StageNoticeType.reconnecting:
      case StageNoticeType.error:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final stage = ref.watch(stageControllerProvider);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(stageControllerProvider.notifier);
    final pluginStates = ref.watch(pluginEnabledStatesProvider);
    final todayEnergy = ref.watch(todayEnergyLogStreamProvider).asData?.value;
    final providerDesc = settings.activeRealtimeConfig.descriptor;

    final scrapbookActive = pluginStates[ScrapbookPlugin.pluginId] ?? true;
    final scheduleActive = pluginStates[EnergySchedulePlugin.pluginId] ?? true;
    final memoryActive = pluginStates[MemorySoulPlugin.pluginId] ?? true;
    final activePluginCount = <bool>[
      memoryActive,
      scrapbookActive,
      scheduleActive,
    ].where((bool v) => v).length;

    return Scaffold(
      body: GestureDetector(
        onHorizontalDragEnd: (DragEndDetails details) {
          if ((details.primaryVelocity ?? 0) > 420 && scrapbookActive) {
            _openNotes();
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
                    // ── Dynamic Top Bar (Adapts to Active Plugins) ─────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                      child: Row(
                        children: <Widget>[
                          if (scrapbookActive) ...<Widget>[
                            _TopGlassButton(
                              key: const Key('stage_notes_btn'),
                              icon: Icons.auto_stories_outlined,
                              label: '手帐',
                              showBadgeDot: stage.hasUnreadNote,
                              onTap: _openNotes,
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (scheduleActive)
                            _TopGlassButton(
                              key: const Key('stage_schedule_btn'),
                              icon: Icons.battery_charging_full_rounded,
                              label: todayEnergy != null
                                  ? '日程 ${todayEnergy.level}/5'
                                  : '能量日程',
                              onTap: _openEnergySchedule,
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
                            onTap: _openSettings,
                          ),
                        ],
                      ),
                    ),

                    // ── Unmistakable Presence & Billing Status Pill ────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: _PresenceStatusBanner(
                        stage: stage,
                        providerShortName: providerDesc.shortName,
                        durationLabel: _formatDuration(stage.callDurationSec),
                        onToggleSpeaker: stage.isCallActive
                            ? controller.toggleSpeakerphone
                            : null,
                        onToggleMute: stage.isPresenceEngaged
                            ? controller.toggleMute
                            : null,
                      ),
                    ),

                    // ── Central Companion Stage (65% Viewport Focus) ───────
                    Expanded(
                      flex: 65,
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: AvatarStage(
                            skin: stage.activeAvatar,
                            snapshot: stage.avatarSnapshot,
                            onTapAvatar: _onShortPetAvatar,
                            onLongPressStart: _onLongPetStart,
                            onLongPressEnd: _onLongPetEnd,
                          ),
                        ),
                      ),
                    ),

                    // ── Live Subtitle / Clear Mode Hint Area ───────────────
                    SizedBox(
                      height: 66,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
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
                                  key: ValueKey<String>(
                                    'hint_${stage.presenceMode.name}_${stage.presencePhase.name}_${stage.autoCloseSecondsLeft}',
                                  ),
                                  child: Text(
                                    _buildStageHint(
                                      stage: stage,
                                      providerName: providerDesc.displayName,
                                      silenceGateOn: settings.enableSilenceGate,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.4,
                                      fontWeight: FontWeight.w500,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),

                    // ── Zero-Dial Companion Control Dock ───────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: <Widget>[
                          _DockSecondaryButton(
                            key: const Key('stage_plugins_btn'),
                            icon: Icons.extension_rounded,
                            label: '插件 ($activePluginCount)',
                            active: activePluginCount > 0,
                            enabled: true,
                            onTap: _openPluginHub,
                          ),
                          _PresenceActionCapsule(
                            key: const Key('stage_presence_btn'),
                            stage: stage,
                            durationLabel: _formatDuration(
                              stage.callDurationSec,
                            ),
                            onTap: _onPrimaryDockTap,
                            onLongPress: _onPrimaryDockLongPress,
                          ),
                          _DockSecondaryButton(
                            key: const Key('stage_camera_btn'),
                            icon: stage.isCameraEnabled
                                ? Icons.videocam_rounded
                                : Icons.videocam_off_outlined,
                            label: stage.isCameraEnabled ? '共视开' : '共视',
                            active: stage.isCameraEnabled,
                            enabled: true,
                            onTap: controller.toggleCamera,
                          ),
                        ],
                      ),
                    ),

                    // ── Pull-Up Handle for Secondary Text Drawer ───────────
                    GestureDetector(
                      key: const Key('stage_drawer_handle'),
                      onTap: _openTranscriptDrawer,
                      onVerticalDragEnd: (DragEndDetails details) {
                        if ((details.primaryVelocity ?? 0) < -180) {
                          _openTranscriptDrawer();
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
                              '上拉打开实时字幕与文字输入抽屉',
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

                // ── Non-Intrusive Top Card Notice (Plugins / Auto-Close) ──
                if (stage.activeNotice != null)
                  Positioned(
                    top: 66,
                    left: 0,
                    right: 0,
                    child: StageNoticeBanner(
                      notice: stage.activeNotice!,
                      onDismiss: controller.dismissNotice,
                      onAction: stage.activeNotice!.actionLabel != null
                          ? () => _handleNoticeAction(stage.activeNotice!)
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

  String _buildStageHint({
    required StageUiState stage,
    required String providerName,
    required bool silenceGateOn,
  }) {
    if (stage.presencePhase == PresencePhase.disconnected) {
      return '短摸头：持续自由对话 · 长按摸头：智能感应（说完自动断开省流）\n当前引擎：$providerName · 未连线 0 消耗';
    }
    if (stage.presencePhase == PresencePhase.sensingLocal) {
      return stage.cadenceSummary.isNotEmpty
          ? stage.cadenceSummary
          : '端侧人声感应中（0 云端消耗）· 直接开口即可毫秒唤醒不丢首字';
    }
    if (stage.presencePhase == PresencePhase.autoClosing) {
      return '评估本轮交流已结束 · ${stage.autoCloseSecondsLeft} 秒后自动断开省流（继续开口即可取消）';
    }
    if (stage.avatarSnapshot.state == AvatarVisualState.speaking) {
      return '轻点形象或直接插话即可随时打断';
    }
    if (!stage.aecHardwareActive) {
      return '音频采集未就绪，请点下方小憩重置后再唤醒';
    }
    final modeTag = stage.presenceMode == PresenceMode.smartAutoEnd
        ? '智能感应模式 · 说完自动断开'
        : '持续对话模式 · 随时开口交流';
    final saveTag = silenceGateOn && stage.silenceSavingsPercent > 0
        ? ' · 静音省流 ${stage.silenceSavingsPercent}%'
        : '';
    return '$modeTag$saveTag';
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
          horizontal: label != null ? 11 : 9,
          vertical: 8,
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
                Icon(icon, size: 17, color: palette.textPrimary),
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
              const SizedBox(width: 5),
              Text(
                label!,
                style: TextStyle(
                  fontSize: 12.5,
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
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
              size: 16,
              color: isAura ? palette.accentPrimary : palette.accentWarm,
            ),
            const SizedBox(width: 5),
            Text(
              activeSkin.displayName,
              style: TextStyle(
                fontSize: 12.5,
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

class _PresenceStatusBanner extends StatelessWidget {
  const _PresenceStatusBanner({
    required this.stage,
    required this.providerShortName,
    required this.durationLabel,
    this.onToggleSpeaker,
    this.onToggleMute,
  });

  final StageUiState stage;
  final String providerShortName;
  final String durationLabel;
  final VoidCallback? onToggleSpeaker;
  final VoidCallback? onToggleMute;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;

    final (
      Color badgeColor,
      IconData icon,
      String title,
    ) = switch (stage.presencePhase) {
      PresencePhase.disconnected => (
        palette.textMuted,
        Icons.bedtime_rounded,
        '已断开 · 小憩中（0消耗）',
      ),
      PresencePhase.sensingLocal => (
        palette.accentPrimary,
        Icons.graphic_eq_rounded,
        '智能感应待命 · 0云消耗',
      ),
      PresencePhase.connecting => (
        palette.accentViolet,
        Icons.sync_rounded,
        '正在唤醒连线 · $providerShortName',
      ),
      PresencePhase.activeLive => (
        stage.presenceMode == PresenceMode.smartAutoEnd
            ? palette.accentWarm
            : palette.accentPrimary,
        Icons.record_voice_over_rounded,
        '${stage.presenceMode.label}中 · $durationLabel · $providerShortName',
      ),
      PresencePhase.autoClosing => (
        palette.accentWarm,
        Icons.timelapse_rounded,
        '本轮将结束 · ${stage.autoCloseSecondsLeft}s 后自动断开',
      ),
      PresencePhase.reconnecting => (
        palette.accentWarm,
        Icons.wifi_tethering_error_rounded,
        '波动重连中 · $providerShortName',
      ),
      PresencePhase.error => (
        palette.danger,
        Icons.error_outline_rounded,
        '连接已中断 · 请重试',
      ),
    };

    final isLiveHighlight = stage.presencePhase != PresencePhase.disconnected;

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        AnimatedContainer(
          key: const Key('stage_presence_status_pill'),
          duration: const Duration(milliseconds: 240),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: isLiveHighlight
                ? badgeColor.withValues(alpha: palette.isDark ? 0.22 : 0.14)
                : palette.glassSurface,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: isLiveHighlight
                  ? badgeColor.withValues(alpha: 0.72)
                  : palette.borderSubtle,
              width: isLiveHighlight ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 15, color: badgeColor),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isLiveHighlight
                      ? palette.textPrimary
                      : palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (stage.isPresenceEngaged && onToggleMute != null)
          InkWell(
            key: const Key('stage_mute_btn'),
            onTap: onToggleMute,
            borderRadius: BorderRadius.circular(99),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: stage.isMuted
                    ? palette.danger.withValues(alpha: 0.18)
                    : palette.glassSurface,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: stage.isMuted ? palette.danger : palette.borderSubtle,
                ),
              ),
              child: Icon(
                stage.isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                size: 15,
                color: stage.isMuted ? palette.danger : palette.textPrimary,
              ),
            ),
          ),
        if (stage.isCallActive && onToggleSpeaker != null)
          InkWell(
            onTap: onToggleSpeaker,
            borderRadius: BorderRadius.circular(99),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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
    );
  }
}

class _PresenceActionCapsule extends StatelessWidget {
  const _PresenceActionCapsule({
    super.key,
    required this.stage,
    required this.durationLabel,
    required this.onTap,
    required this.onLongPress,
  });

  final StageUiState stage;
  final String durationLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final engaged = stage.isPresenceEngaged;
    final connecting = stage.presencePhase == PresencePhase.connecting;

    final Color bg = engaged ? palette.surfaceElevated : palette.accentPrimary;
    final Color fg = engaged ? palette.danger : palette.onAccentPrimary;
    final Color borderColor = engaged
        ? palette.danger.withValues(alpha: 0.65)
        : palette.accentPrimary;

    final String primaryLabel;
    final String subLabel;
    if (!engaged) {
      primaryLabel = '轻拍对话';
      subLabel = '长按智能感应';
    } else if (stage.presencePhase == PresencePhase.sensingLocal) {
      primaryLabel = '结束感应';
      subLabel = '当前 0 云消耗';
    } else if (stage.presencePhase == PresencePhase.autoClosing) {
      primaryLabel = '立即断开';
      subLabel = '${stage.autoCloseSecondsLeft}s 后自动小憩';
    } else {
      primaryLabel = '结束小憩';
      subLabel = '${stage.presenceMode.label} $durationLabel';
    }

    return GestureDetector(
      onTap: onTap,
      onLongPress: engaged ? null : onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: borderColor, width: 1.5),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: borderColor.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (connecting)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
              )
            else
              Icon(
                engaged ? Icons.bedtime_rounded : Icons.pets_rounded,
                size: 20,
                color: fg,
              ),
            const SizedBox(width: 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  primaryLabel,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                Text(
                  subLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: engaged
                        ? palette.textSecondary
                        : fg.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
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
        ? palette.accentWarm.withValues(alpha: palette.isDark ? 0.22 : 0.14)
        : palette.glassSurface;
    final border = active
        ? palette.accentWarm.withValues(alpha: 0.65)
        : palette.borderSubtle;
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
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: border),
            ),
            child: Icon(icon, size: 22, color: fg),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: enabled ? palette.textSecondary : palette.textMuted,
          ),
        ),
      ],
    );
  }
}
