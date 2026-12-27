import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

import '../../core/bus/agent_bus.dart';
import '../../core/cache/audio_traffic_optimizer.dart';
import '../../core/cache/prompt_cache_optimizer.dart';
import '../../core/llm/llm_provider_client.dart';
import '../../core/notes/daily_note_generator.dart';
import '../../core/protocol/o5_events.dart';
import '../../core/session/realtime_session_client.dart';
import '../../core/session/realtime_session_registry.dart';
import '../../core/session/semantic_v5_session_engine.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/avatar_models.dart';
import '../../domain/models/call_models.dart';
import '../../domain/models/provider_models.dart';
import '../../duflex/camera_frame_sampler.dart';
import '../../duflex/foreground_memory_assembler.dart';
import '../../duflex/native_aec_bridge.dart';
import '../../duflex/output_router.dart';
import '../../storage/app_database.dart';
import '../../storage/secure_config_store.dart';

// ── Core Infrastructure Providers ────────────────────────────────────────────

final appDatabaseProvider = Provider<AppDatabase>((Ref ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final secureConfigStoreProvider = Provider<SecureConfigStore>((Ref ref) {
  return SecureConfigStore();
});

final agentBusProvider = Provider<AgentBus>((Ref ref) {
  final bus = AgentBus();
  ref.onDispose(bus.dispose);
  return bus;
});

final promptCacheOptimizerProvider = Provider<PromptCacheOptimizer>((Ref ref) {
  return PromptCacheOptimizer();
});

final llmProviderClientProvider = Provider<LlmProviderClient>((Ref ref) {
  return LlmProviderClient(
    cacheOptimizer: ref.watch(promptCacheOptimizerProvider),
  );
});

final realtimeSessionRegistryProvider = Provider<RealtimeSessionRegistry>((
  Ref ref,
) {
  return RealtimeSessionRegistry(
    cacheOptimizer: ref.watch(promptCacheOptimizerProvider),
  );
});

final nativeAecBridgeProvider = Provider<NativeAecBridge>((Ref ref) {
  final bridge = NativeAecBridge();
  ref.onDispose(bridge.dispose);
  return bridge;
});

final outputRouterProvider = Provider<OutputRouter>(
  (Ref ref) => OutputRouter(),
);

final dailyNoteGeneratorProvider = Provider<DailyNoteGenerator>((Ref ref) {
  return DailyNoteGenerator(
    database: ref.watch(appDatabaseProvider),
    agentBus: ref.watch(agentBusProvider),
    llmClient: ref.watch(llmProviderClientProvider),
  );
});

final foregroundMemoryAssemblerProvider = Provider<ForegroundMemoryAssembler>((
  Ref ref,
) {
  return ForegroundMemoryAssembler(database: ref.watch(appDatabaseProvider));
});

// ── Last Cache Metrics Telemetry ─────────────────────────────────────────────

class LastCacheMetricsNotifier extends Notifier<CacheUsageMetrics?> {
  @override
  CacheUsageMetrics? build() => null;

  void record(CacheUsageMetrics metrics) {
    state = metrics;
  }
}

final lastCacheMetricsProvider =
    NotifierProvider<LastCacheMetricsNotifier, CacheUsageMetrics?>(
      LastCacheMetricsNotifier.new,
    );

// ── Settings Controller ──────────────────────────────────────────────────────

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    Future<void>.microtask(_hydrate);
    return AppSettings();
  }

  Future<void> _hydrate() async {
    final loaded = await ref.read(secureConfigStoreProvider).load();
    state = loaded;
  }

  Future<void> updateSettings(AppSettings next) async {
    state = next;
    await ref.read(secureConfigStoreProvider).save(next);
  }

  Future<void> setDefaultAvatar(AvatarSkinType skin) {
    return updateSettings(state.copyWith(defaultAvatar: skin));
  }

  Future<void> setActiveProvider(AiProviderId providerId) {
    return updateSettings(state.copyWith(activeProvider: providerId));
  }

  Future<void> setUseSeparateNoteProvider(bool enabled) {
    return updateSettings(state.copyWith(useSeparateNoteProvider: enabled));
  }

  Future<void> setNoteProvider(AiProviderId providerId) {
    return updateSettings(state.copyWith(noteProvider: providerId));
  }

  Future<void> setEnablePromptCaching(bool enabled) {
    return updateSettings(state.copyWith(enablePromptCaching: enabled));
  }

  Future<void> setEnableSilenceGate(bool enabled) {
    return updateSettings(state.copyWith(enableSilenceGate: enabled));
  }

  Future<void> updateProviderProfile(ProviderProfileConfig profile) {
    return updateSettings(state.withUpdatedProfile(profile));
  }

  Future<void> setVoiceForActiveProvider(String voiceId) {
    final updated = state.activeRealtimeConfig.copyWith(realtimeVoice: voiceId);
    return updateProviderProfile(updated);
  }

  Future<void> setDefaultNoteStyle(String styleId) {
    return updateSettings(state.copyWith(defaultNoteStyleId: styleId));
  }

  Future<void> setShowLiveSubtitle(bool enabled) {
    return updateSettings(state.copyWith(showLiveSubtitle: enabled));
  }

  Future<void> setThemeMode(AppThemeMode mode) {
    return updateSettings(state.copyWith(themeMode: mode));
  }

  Future<void> setDailyReminder({bool? enabled, String? time}) {
    return updateSettings(
      state.copyWith(
        dailyReminderEnabled: enabled ?? state.dailyReminderEnabled,
        dailyReminderTime: time ?? state.dailyReminderTime,
      ),
    );
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

// ── Stage / Full-Duplex Call Controller ──────────────────────────────────────

@immutable
class StageUiState {
  const StageUiState({
    this.activeAvatar = AvatarSkinType.aura,
    this.avatarSnapshot = const AvatarRenderSnapshot(),
    this.connectionState = CallConnectionState.idle,
    this.isMuted = false,
    this.isSpeakerphone = true,
    this.audioRoute = AudioRouteKind.speaker,
    this.aecHardwareActive = true,
    this.isCameraEnabled = false,
    this.hasUnreadNote = false,
    this.liveSubtitle = '',
    this.transcript = const <TranscriptEntry>[],
    this.activeNotice,
    this.callDurationSec = 0,
    this.silenceSavingsPercent = 0,
  });

  final AvatarSkinType activeAvatar;
  final AvatarRenderSnapshot avatarSnapshot;
  final CallConnectionState connectionState;
  final bool isMuted;
  final bool isSpeakerphone;
  final AudioRouteKind audioRoute;
  final bool aecHardwareActive;
  final bool isCameraEnabled;
  final bool hasUnreadNote;
  final String liveSubtitle;
  final List<TranscriptEntry> transcript;
  final StageCardNotice? activeNotice;
  final int callDurationSec;
  final int silenceSavingsPercent;

  bool get isCallActive =>
      connectionState == CallConnectionState.connected ||
      connectionState == CallConnectionState.connecting ||
      connectionState == CallConnectionState.reconnecting;

  StageUiState copyWith({
    AvatarSkinType? activeAvatar,
    AvatarRenderSnapshot? avatarSnapshot,
    CallConnectionState? connectionState,
    bool? isMuted,
    bool? isSpeakerphone,
    AudioRouteKind? audioRoute,
    bool? aecHardwareActive,
    bool? isCameraEnabled,
    bool? hasUnreadNote,
    String? liveSubtitle,
    List<TranscriptEntry>? transcript,
    StageCardNotice? activeNotice,
    bool clearNotice = false,
    int? callDurationSec,
    int? silenceSavingsPercent,
  }) {
    return StageUiState(
      activeAvatar: activeAvatar ?? this.activeAvatar,
      avatarSnapshot: avatarSnapshot ?? this.avatarSnapshot,
      connectionState: connectionState ?? this.connectionState,
      isMuted: isMuted ?? this.isMuted,
      isSpeakerphone: isSpeakerphone ?? this.isSpeakerphone,
      audioRoute: audioRoute ?? this.audioRoute,
      aecHardwareActive: aecHardwareActive ?? this.aecHardwareActive,
      isCameraEnabled: isCameraEnabled ?? this.isCameraEnabled,
      hasUnreadNote: hasUnreadNote ?? this.hasUnreadNote,
      liveSubtitle: liveSubtitle ?? this.liveSubtitle,
      transcript: transcript ?? this.transcript,
      activeNotice: clearNotice ? null : (activeNotice ?? this.activeNotice),
      callDurationSec: callDurationSec ?? this.callDurationSec,
      silenceSavingsPercent:
          silenceSavingsPercent ?? this.silenceSavingsPercent,
    );
  }
}

class StageController extends Notifier<StageUiState> {
  final Uuid _uuid = const Uuid();
  final CameraFrameSampler _frameSampler = CameraFrameSampler();
  final AudioTrafficOptimizer _audioOptimizer = AudioTrafficOptimizer();

  RealtimeSessionClient? _session;
  StreamSubscription<SessionInboundUpdate>? _sessionSub;
  StreamSubscription<NativeAudioFrameEvent>? _audioSub;
  StreamSubscription<BusMessage>? _busSub;

  Timer? _durationTimer;
  Timer? _interruptPulseTimer;
  CameraController? _cameraController;
  List<CameraDescription> _availableCameras = const <CameraDescription>[];
  int _selectedCameraIndex = 0;

  String? _activeConversationId;
  DateTime? _conversationStartedAt;
  final StringBuffer _currentAiBuffer = StringBuffer();
  final BytesBuilder _uplinkPcmBuffer = BytesBuilder(copy: false);
  DateTime _lastBargeInAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _capturingCameraFrame = false;
  bool _sessionReadyForMedia = false;
  bool _liveSubtitleIsStatusBanner = false;

  CameraController? get cameraController => _cameraController;

  @override
  StageUiState build() {
    final settings = ref.read(settingsControllerProvider);
    ref.listen<AppSettings>(settingsControllerProvider, (prev, next) {
      if (prev?.defaultAvatar != next.defaultAvatar && !state.isCallActive) {
        state = state.copyWith(activeAvatar: next.defaultAvatar);
      }
    });

    final bus = ref.read(agentBusProvider);
    _busSub?.cancel();
    _busSub = bus.stream.listen(_onBusMessage);
    Future<void>.microtask(_loadRecentTranscript);

    ref.onDispose(() {
      _durationTimer?.cancel();
      _interruptPulseTimer?.cancel();
      _sessionSub?.cancel();
      _audioSub?.cancel();
      _busSub?.cancel();
      _cameraController?.dispose();
    });

    return StageUiState(activeAvatar: settings.defaultAvatar);
  }

  Future<void> _loadRecentTranscript() async {
    final db = ref.read(appDatabaseProvider);
    final rows = await db.getRecentMessages(limit: 24);
    if (rows.isEmpty) return;
    state = state.copyWith(
      transcript: rows
          .map(
            (Message m) => TranscriptEntry(
              id: m.id,
              role: TranscriptRole.fromWire(m.role),
              text: m.transcript,
              createdAt: m.createdAt,
              hadCameraFrame: m.hadCameraFrame,
            ),
          )
          .toList(),
    );
  }

  void _onBusMessage(BusMessage message) {
    final router = ref.read(outputRouterProvider);
    final card = router.mapBusMessageToCard(message);
    if (message.topic == BusTopics.noteGenerating) {
      state = state.copyWith(
        avatarSnapshot: state.avatarSnapshot.copyWith(
          isBackgroundWorking: true,
          state: state.isCallActive
              ? state.avatarSnapshot.state
              : AvatarVisualState.backgroundWorking,
        ),
      );
    } else if (message.topic == BusTopics.noteCompleted) {
      state = state.copyWith(
        hasUnreadNote: true,
        activeNotice: card,
        avatarSnapshot: state.avatarSnapshot.copyWith(
          isBackgroundWorking: false,
          state:
              state.avatarSnapshot.state == AvatarVisualState.backgroundWorking
              ? AvatarVisualState.idle
              : state.avatarSnapshot.state,
        ),
      );
    } else if (message.topic == BusTopics.noteFailed) {
      state = state.copyWith(
        activeNotice: card,
        avatarSnapshot: state.avatarSnapshot.copyWith(
          isBackgroundWorking: false,
        ),
      );
    } else if (card != null) {
      state = state.copyWith(activeNotice: card);
    }
  }

  void toggleAvatarSkin() {
    final next = state.activeAvatar == AvatarSkinType.aura
        ? AvatarSkinType.pet
        : AvatarSkinType.aura;
    state = state.copyWith(activeAvatar: next);
    ref.read(settingsControllerProvider.notifier).setDefaultAvatar(next);
  }

  void tapAvatarInteraction() {
    state = state.copyWith(
      avatarSnapshot: state.avatarSnapshot.copyWith(
        tapPulseCount: state.avatarSnapshot.tapPulseCount + 1,
      ),
    );
  }

  void dismissNotice() {
    state = state.copyWith(clearNotice: true);
  }

  void markNotesViewed() {
    if (state.hasUnreadNote) {
      state = state.copyWith(hasUnreadNote: false);
    }
  }

  bool get needsApiKeyGuide {
    return !ref
        .read(settingsControllerProvider)
        .activeRealtimeConfig
        .hasRealtimeCredentials;
  }

  Future<void> startCall() async {
    if (state.isCallActive) return;

    final settings = ref.read(settingsControllerProvider);
    final realtimeConfig = settings.activeRealtimeConfig;
    if (!realtimeConfig.hasRealtimeCredentials) {
      state = state.copyWith(
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '尚未配置 ${realtimeConfig.descriptor.displayName}',
          subtitle: '请前往设置页填写真实 API 密钥后再开始通话。',
          type: StageNoticeType.error,
        ),
      );
      return;
    }

    final micGranted = await _requestPermissionSafely(Permission.microphone);
    if (!micGranted) {
      state = state.copyWith(
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '需要麦克风权限',
          subtitle: '请在系统设置中允许麦克风访问以开始全双工语音通话。',
          type: StageNoticeType.error,
        ),
      );
      return;
    }

    final convId = _uuid.v4();
    final now = DateTime.now();
    _activeConversationId = convId;
    _conversationStartedAt = now;
    _currentAiBuffer.clear();
    _uplinkPcmBuffer.clear();
    _audioOptimizer.reset();
    _sessionReadyForMedia = false;
    _liveSubtitleIsStatusBanner = true;

    state = state.copyWith(
      connectionState: CallConnectionState.connecting,
      callDurationSec: 0,
      silenceSavingsPercent: 0,
      liveSubtitle: '正在连接 ${realtimeConfig.descriptor.displayName}…',
      avatarSnapshot: state.avatarSnapshot.copyWith(
        state: AvatarVisualState.thinking,
        isReconnecting: false,
      ),
      clearNotice: true,
    );

    try {
      await ref
          .read(appDatabaseProvider)
          .createConversation(
            id: convId,
            startedAt: now,
            avatarType: state.activeAvatar.id,
          );

      final assembler = ref.read(foregroundMemoryAssemblerProvider);
      final structuredPrompt = await assembler.buildStructuredPrompt(
        activeAvatar: state.activeAvatar,
        settings: settings,
      );
      final tools = assembler.buildSessionTools();

      final client = ref
          .read(realtimeSessionRegistryProvider)
          .createFor(realtimeConfig.providerId);
      _session = client;

      await _sessionSub?.cancel();
      _sessionSub = client.updates.listen(_handleSessionUpdate);

      // Start dual sample-rate hardware AEC (16kHz uplink, provider-native 24kHz/16kHz downlink)
      final aecBridge = ref.read(nativeAecBridgeProvider);
      await _audioSub?.cancel();
      _audioSub = aecBridge.events.listen(_handleNativeAudioEvent);
      final hardwareStarted = await aecBridge.startCallAudio(
        inputSampleRate: client.preferredInputSampleRate,
        playbackSampleRate: client.preferredOutputSampleRate,
        speakerphone: state.isSpeakerphone,
      );

      final audioErr = hardwareStarted
          ? null
          : await aecBridge.getLastAudioError();
      state = state.copyWith(
        aecHardwareActive: hardwareStarted,
        activeNotice: !hardwareStarted
            ? StageCardNotice(
                id: _uuid.v4(),
                title: '音频采集启动失败',
                subtitle: audioErr ?? '请确认已授予麦克风权限并重新拨通。',
                type: StageNoticeType.error,
              )
            : state.activeNotice,
      );

      _durationTimer?.cancel();
      _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (state.isCallActive) {
          state = state.copyWith(
            callDurationSec: state.callDurationSec + 1,
            silenceSavingsPercent: (_audioOptimizer.savingsRatio * 100).round(),
          );
        }
      });

      await client.connect(
        config: realtimeConfig,
        prompt: structuredPrompt,
        tools: tools,
        enablePromptCaching: settings.enablePromptCaching,
      );
    } catch (e) {
      state = state.copyWith(
        connectionState: CallConnectionState.error,
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '启动通话失败',
          subtitle: '$e',
          type: StageNoticeType.error,
        ),
      );
    }
  }

  Future<void> hangUp() async {
    _durationTimer?.cancel();
    _durationTimer = null;
    _sessionReadyForMedia = false;
    _liveSubtitleIsStatusBanner = false;
    await _disableCameraInternal();

    await ref.read(nativeAecBridgeProvider).stopCallAudio();
    await _audioSub?.cancel();
    _audioSub = null;

    await _session?.disconnect();
    await _sessionSub?.cancel();
    _sessionSub = null;
    _session = null;

    if (_currentAiBuffer.isNotEmpty) {
      await _persistTranscript(
        TranscriptRole.assistant,
        _currentAiBuffer.toString(),
      );
      _currentAiBuffer.clear();
    }

    final convId = _activeConversationId;
    final startedAt = _conversationStartedAt;
    if (convId != null && startedAt != null) {
      final ended = DateTime.now();
      await ref
          .read(appDatabaseProvider)
          .finishConversation(
            id: convId,
            endedAt: ended,
            durationSec: ended.difference(startedAt).inSeconds,
          );
    }
    _activeConversationId = null;
    _conversationStartedAt = null;

    state = state.copyWith(
      connectionState: CallConnectionState.idle,
      isMuted: false,
      liveSubtitle: '',
      avatarSnapshot: state.avatarSnapshot.copyWith(
        state: state.avatarSnapshot.isBackgroundWorking
            ? AvatarVisualState.backgroundWorking
            : AvatarVisualState.idle,
        userAudioLevel: 0.0,
        aiAudioLevel: 0.0,
        isReconnecting: false,
        interruptPulse: 0.0,
      ),
    );
  }

  void _handleNativeAudioEvent(NativeAudioFrameEvent event) {
    if (!state.isCallActive) return;

    final userRms = state.isMuted ? 0.0 : event.userRms;
    final speakingNow =
        state.avatarSnapshot.state == AvatarVisualState.speaking;

    // Instant client-side barge-in detection (<150ms visual + audio queue flush)
    if (!state.isMuted &&
        speakingNow &&
        userRms > 0.34 &&
        DateTime.now().difference(_lastBargeInAt) >
            const Duration(milliseconds: 500)) {
      unawaited(triggerBargeIn());
    }

    AvatarVisualState nextVisual = state.avatarSnapshot.state;
    if (userRms > 0.14 &&
        nextVisual != AvatarVisualState.speaking &&
        nextVisual != AvatarVisualState.interrupted) {
      nextVisual = AvatarVisualState.listening;
    } else if (userRms <= 0.08 && nextVisual == AvatarVisualState.listening) {
      nextVisual = AvatarVisualState.idle;
    }

    state = state.copyWith(
      audioRoute: event.route ?? state.audioRoute,
      aecHardwareActive: event.aecEnabled,
      avatarSnapshot: state.avatarSnapshot.copyWith(
        state: nextVisual,
        userAudioLevel: userRms,
        aiAudioLevel: event.aiRms > 0.01
            ? event.aiRms
            : state.avatarSnapshot.aiAudioLevel,
      ),
    );

    final pcm = event.pcm16Chunk;
    final session = _session;
    if (pcm != null &&
        pcm.isNotEmpty &&
        session != null &&
        _sessionReadyForMedia) {
      _uplinkPcmBuffer.add(pcm);
      final chunkBytes = session.audioUnitChunkBytes;
      if (_uplinkPcmBuffer.length >= chunkBytes) {
        final buffered = _uplinkPcmBuffer.takeBytes();
        var offset = 0;
        final enableSilenceGate = ref
            .read(settingsControllerProvider)
            .enableSilenceGate;
        while (buffered.length - offset >= chunkBytes) {
          final unitBytes = Uint8List.fromList(
            buffered.sublist(offset, offset + chunkBytes),
          );
          offset += chunkBytes;
          // Continuous-clock providers (e.g. MiniCPM-o semantic-v5) must receive
          // every fixed-rate unit to keep the server turn clock advancing.
          final useSilenceGate =
              enableSilenceGate &&
              !state.isMuted &&
              !session.requiresContinuousAudioClock;
          final shouldSend = session.requiresContinuousAudioClock
              ? !state.isMuted
              : _audioOptimizer.shouldForwardChunk(
                  enabled: useSilenceGate,
                  pcm16Mono: unitBytes,
                  precomputedRms: null,
                );
          final frame = _frameSampler.consumeLatestFrame();
          if (session.requiresContinuousAudioClock ||
              shouldSend ||
              frame != null) {
            unawaited(
              session.sendAudioUnit(
                pcm16Mono16k: shouldSend ? unitBytes : Uint8List(0),
                jpegFrameBase64: frame,
              ),
            );
          }
        }
        if (offset < buffered.length) {
          _uplinkPcmBuffer.add(buffered.sublist(offset));
        }
      }
    }
  }

  void _handleSessionUpdate(SessionInboundUpdate update) {
    if (update.readyForMedia) {
      _sessionReadyForMedia = true;
    }

    if (update.connectionState != null) {
      final conn = update.connectionState!;
      final reconnecting = conn == CallConnectionState.reconnecting;
      if (reconnecting ||
          conn == CallConnectionState.idle ||
          conn == CallConnectionState.error) {
        _sessionReadyForMedia = false;
      }
      if (conn == CallConnectionState.error) {
        _durationTimer?.cancel();
        _durationTimer = null;
        unawaited(_disableCameraInternal());
        unawaited(ref.read(nativeAecBridgeProvider).stopCallAudio());
      }
      String nextSubtitle = state.liveSubtitle;
      if (conn == CallConnectionState.error ||
          conn == CallConnectionState.idle) {
        nextSubtitle = '';
        _liveSubtitleIsStatusBanner = false;
      } else if (update.statusBanner != null) {
        nextSubtitle = update.statusBanner!;
        _liveSubtitleIsStatusBanner = true;
      } else if (conn == CallConnectionState.connected &&
          _liveSubtitleIsStatusBanner) {
        nextSubtitle = '';
        _liveSubtitleIsStatusBanner = false;
      }
      state = state.copyWith(
        connectionState: conn,
        liveSubtitle: nextSubtitle,
        avatarSnapshot: state.avatarSnapshot.copyWith(
          isReconnecting: reconnecting,
          state:
              conn == CallConnectionState.connected &&
                  state.avatarSnapshot.state == AvatarVisualState.thinking
              ? AvatarVisualState.idle
              : (conn == CallConnectionState.error
                    ? AvatarVisualState.idle
                    : state.avatarSnapshot.state),
        ),
        activeNotice: reconnecting && update.statusBanner != null
            ? StageCardNotice(
                id: _uuid.v4(),
                title: '连接波动，正在自动重连',
                subtitle: update.statusBanner!,
                type: StageNoticeType.reconnecting,
              )
            : state.activeNotice,
        clearNotice:
            conn == CallConnectionState.connected &&
            state.activeNotice?.type == StageNoticeType.reconnecting,
      );
    }

    if (update.usageMetrics != null) {
      ref.read(lastCacheMetricsProvider.notifier).record(update.usageMetrics!);
    }

    if (update.serverInterrupted) {
      unawaited(ref.read(nativeAecBridgeProvider).flushPlaybackBuffer());
      _applyInterruptVisualPulse();
    }

    if (update.userTranscript != null && update.userTranscript!.isNotEmpty) {
      unawaited(
        _persistTranscript(TranscriptRole.user, update.userTranscript!),
      );
      _liveSubtitleIsStatusBanner = false;
      state = state.copyWith(
        liveSubtitle: '我：${update.userTranscript!}',
        avatarSnapshot: state.avatarSnapshot.copyWith(
          state: AvatarVisualState.thinking,
        ),
      );
    }

    if (update.aiPcmChunk != null && update.aiPcmChunk!.isNotEmpty) {
      unawaited(
        ref
            .read(nativeAecBridgeProvider)
            .enqueuePlaybackPcm(update.aiPcmChunk!),
      );
      state = state.copyWith(
        avatarSnapshot: state.avatarSnapshot.copyWith(
          state: AvatarVisualState.speaking,
          aiAudioLevel: AudioTrafficOptimizer.computePcm16Rms(
            update.aiPcmChunk!,
          ).clamp(0.2, 1.0),
        ),
      );
    }

    if (update.aiTextDelta != null && update.aiTextDelta!.isNotEmpty) {
      _currentAiBuffer.write(update.aiTextDelta);
      _liveSubtitleIsStatusBanner = false;
      state = state.copyWith(
        liveSubtitle: _currentAiBuffer.toString(),
        avatarSnapshot: state.avatarSnapshot.copyWith(
          state: AvatarVisualState.speaking,
        ),
      );
    }

    if (update.aiTurnFinished) {
      final finishedText = _currentAiBuffer.toString().trim();
      _currentAiBuffer.clear();
      if (finishedText.isNotEmpty) {
        unawaited(_persistTranscript(TranscriptRole.assistant, finishedText));
      }
      state = state.copyWith(
        avatarSnapshot: state.avatarSnapshot.copyWith(
          state: AvatarVisualState.idle,
          aiAudioLevel: 0.0,
        ),
      );
    }

    if (update.toolCall != null) {
      unawaited(_handleToolCall(update.toolCall!));
    }

    if (update.errorMessage != null && update.errorMessage!.isNotEmpty) {
      state = state.copyWith(
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '通话连接提示',
          subtitle: update.errorMessage!,
          type: StageNoticeType.error,
        ),
      );
    }
  }

  Future<void> _handleToolCall(O5ToolCallDoneEvent toolCall) async {
    if (toolCall.name == 'generate_daily_note') {
      final settings = ref.read(settingsControllerProvider);
      await _session?.sendToolResult(
        toolCallId: toolCall.toolCallId,
        result: '好呀，今天的小结我已经在后台替你整理起来了，写完会在顶部轻轻提醒你。',
      );
      unawaited(
        ref
            .read(dailyNoteGeneratorProvider)
            .generateForDate(
              dateKey: DailyNoteGenerator.todayDateKey(),
              styleId: settings.defaultNoteStyleId,
              avatarType: state.activeAvatar,
              config: settings.effectiveNoteConfig,
              enablePromptCaching: settings.enablePromptCaching,
            ),
      );
    }
  }

  /// Immediate <150ms barge-in feedback: flushes native audio playback queue,
  /// signals provider interrupt suppression, and snaps avatar to Interrupted -> Listening.
  Future<void> triggerBargeIn() async {
    _lastBargeInAt = DateTime.now();
    await ref.read(nativeAecBridgeProvider).flushPlaybackBuffer();
    await _session?.triggerBargeIn();

    if (_currentAiBuffer.isNotEmpty) {
      final partial = _currentAiBuffer.toString().trim();
      _currentAiBuffer.clear();
      if (partial.isNotEmpty) {
        await _persistTranscript(TranscriptRole.assistant, '$partial（被打断）');
      }
    }

    _applyInterruptVisualPulse();
  }

  void _applyInterruptVisualPulse() {
    _interruptPulseTimer?.cancel();
    state = state.copyWith(
      avatarSnapshot: state.avatarSnapshot.copyWith(
        state: AvatarVisualState.interrupted,
        aiAudioLevel: 0.0,
        interruptPulse: 1.0,
      ),
    );
    _interruptPulseTimer = Timer(const Duration(milliseconds: 140), () {
      if (state.isCallActive) {
        state = state.copyWith(
          avatarSnapshot: state.avatarSnapshot.copyWith(
            state: AvatarVisualState.listening,
            interruptPulse: 0.0,
          ),
        );
      }
    });
  }

  Future<void> sendTextInput(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty) return;

    if (!state.isCallActive) {
      if (needsApiKeyGuide) {
        state = state.copyWith(
          activeNotice: StageCardNotice(
            id: _uuid.v4(),
            title: '请先配置 API 密钥',
            subtitle: '在设置页填入真实密钥并拨通后，方可发送文字指令。',
            type: StageNoticeType.error,
          ),
        );
        return;
      }
      await startCall();
    } else if (state.avatarSnapshot.state == AvatarVisualState.speaking) {
      await triggerBargeIn();
    }

    await _persistTranscript(TranscriptRole.user, text);
    _liveSubtitleIsStatusBanner = false;
    state = state.copyWith(
      liveSubtitle: '我：$text',
      avatarSnapshot: state.avatarSnapshot.copyWith(
        state: AvatarVisualState.thinking,
      ),
    );
    await _session?.sendTextMessage(text);
  }

  Future<void> toggleMute() async {
    final next = !state.isMuted;
    state = state.copyWith(isMuted: next);
    await ref.read(nativeAecBridgeProvider).setMuted(next);
  }

  Future<void> toggleSpeakerphone() async {
    final next = !state.isSpeakerphone;
    state = state.copyWith(
      isSpeakerphone: next,
      audioRoute: next ? AudioRouteKind.speaker : AudioRouteKind.earpiece,
    );
    await ref.read(nativeAecBridgeProvider).setSpeakerphone(next);
  }

  Future<void> toggleCamera() async {
    if (state.isCameraEnabled) {
      await _disableCameraInternal();
      state = state.copyWith(isCameraEnabled: false);
      if (state.isCallActive && _session is SemanticV5SessionEngine) {
        unawaited((_session! as SemanticV5SessionEngine).setVisionMode(false));
      }
      return;
    }

    final activeDesc = ref
        .read(settingsControllerProvider)
        .activeRealtimeConfig
        .descriptor;
    if (!activeDesc.supportsVisionInCall) {
      state = state.copyWith(
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '${activeDesc.shortName} 暂不支持通话中视频',
          subtitle: '请在设置中切换至 Google Gemini 或 MiniCPM-o 5.5 开启实时视觉感知。',
          type: StageNoticeType.info,
        ),
      );
      return;
    }

    final granted = await _requestPermissionSafely(Permission.camera);
    if (!granted) {
      state = state.copyWith(
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '需要摄像头权限',
          subtitle: '请授予相机权限以便开启右上角实时视觉感知小窗。',
          type: StageNoticeType.error,
        ),
      );
      return;
    }

    state = state.copyWith(isCameraEnabled: true);
    await _initCameraController();
    if (state.isCallActive && _session is SemanticV5SessionEngine) {
      unawaited((_session! as SemanticV5SessionEngine).setVisionMode(true));
    }
  }

  Future<void> flipCamera() async {
    if (_availableCameras.length < 2) return;
    _selectedCameraIndex =
        (_selectedCameraIndex + 1) % _availableCameras.length;
    await _initCameraController();
  }

  void requestHighDetailCameraFrame() {
    _frameSampler.requestHighDetailFrame();
  }

  Future<void> _initCameraController() async {
    try {
      _availableCameras = await availableCameras();
      if (_availableCameras.isEmpty) return;
      final desc =
          _availableCameras[_selectedCameraIndex % _availableCameras.length];
      final oldController = _cameraController;
      _cameraController = null;
      if (oldController != null) {
        if (oldController.value.isStreamingImages) {
          await oldController.stopImageStream();
        }
        await oldController.dispose();
      }
      final formatGroup = defaultTargetPlatform == TargetPlatform.iOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.yuv420;
      final controller = CameraController(
        desc,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: formatGroup,
      );
      await controller.initialize();
      await controller.startImageStream(_onCameraImage);
      _cameraController = controller;
      state = state.copyWith(isCameraEnabled: true);
    } catch (_) {
      _cameraController = null;
    }
  }

  void _onCameraImage(CameraImage image) {
    if (!state.isCameraEnabled ||
        !state.isCallActive ||
        !_sessionReadyForMedia ||
        _capturingCameraFrame ||
        !_frameSampler.shouldSampleNow()) {
      return;
    }
    if (image.planes.isEmpty) return;

    _capturingCameraFrame = true;
    try {
      final desc = _availableCameras.isNotEmpty
          ? _availableCameras[_selectedCameraIndex % _availableCameras.length]
          : null;
      final isBgra =
          image.format.group == ImageFormatGroup.bgra8888 ||
          image.planes.length == 1;
      final plane0 = image.planes.first;
      final encoded = _frameSampler.compressRawFrame(
        width: image.width,
        height: image.height,
        format: isBgra
            ? RawCameraPixelFormat.bgra8888
            : RawCameraPixelFormat.yuv420,
        plane0Bytes: plane0.bytes,
        plane0BytesPerRow: plane0.bytesPerRow,
        uBytes: !isBgra && image.planes.length > 1
            ? image.planes[1].bytes
            : null,
        vBytes: !isBgra && image.planes.length > 2
            ? image.planes[2].bytes
            : null,
        uvRowStride: !isBgra && image.planes.length > 1
            ? image.planes[1].bytesPerRow
            : null,
        uvPixelStride: !isBgra && image.planes.length > 1
            ? image.planes[1].bytesPerPixel
            : null,
        sensorOrientation: defaultTargetPlatform == TargetPlatform.iOS
            ? 0
            : (desc?.sensorOrientation ?? 0),
        isFrontCamera: desc?.lensDirection == CameraLensDirection.front,
      );
      if (encoded != null) {
        unawaited(
          _session?.sendAudioUnit(
            pcm16Mono16k: Uint8List(0),
            jpegFrameBase64: encoded,
          ),
        );
      }
    } catch (_) {
      // Ignore single-frame stream conversion contention.
    } finally {
      _capturingCameraFrame = false;
    }
  }

  Future<void> _disableCameraInternal() async {
    _frameSampler.reset();
    final controller = _cameraController;
    _cameraController = null;
    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (_) {
        // Ignore stream shutdown errors during hang-up.
      }
      await controller.dispose();
    }
  }

  Future<void> _persistTranscript(TranscriptRole role, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final entry = TranscriptEntry(
      id: _uuid.v4(),
      role: role,
      text: trimmed,
      createdAt: DateTime.now(),
      hadCameraFrame: state.isCameraEnabled,
    );
    state = state.copyWith(
      transcript: <TranscriptEntry>[...state.transcript, entry],
    );

    var convId = _activeConversationId;
    final db = ref.read(appDatabaseProvider);
    if (convId == null) {
      convId = _uuid.v4();
      _activeConversationId = convId;
      await db.createConversation(
        id: convId,
        startedAt: entry.createdAt,
        avatarType: state.activeAvatar.id,
      );
    }
    await db.insertMessage(
      id: entry.id,
      conversationId: convId,
      role: role.wireValue,
      transcript: entry.text,
      createdAt: entry.createdAt,
      hadCameraFrame: entry.hadCameraFrame,
    );
  }

  Future<bool> _requestPermissionSafely(Permission permission) async {
    try {
      final status = await permission.status;
      if (status.isGranted || status.isLimited) return true;
      final requested = await permission.request();
      return requested.isGranted || requested.isLimited;
    } catch (_) {
      // Headless widget tests do not implement permission_handler channel.
      return true;
    }
  }
}

final stageControllerProvider = NotifierProvider<StageController, StageUiState>(
  StageController.new,
);

// ── Daily Notes Streams & Queries ────────────────────────────────────────────

class NoteSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;
}

final noteSearchQueryProvider =
    NotifierProvider<NoteSearchQueryNotifier, String>(
      NoteSearchQueryNotifier.new,
    );

final noteStylesStreamProvider = StreamProvider<List<NoteStyle>>((Ref ref) {
  return ref.watch(appDatabaseProvider).watchNoteStyles();
});

final dailyNotesStreamProvider = StreamProvider<List<DailyNote>>((Ref ref) {
  final query = ref.watch(noteSearchQueryProvider);
  return ref.watch(appDatabaseProvider).watchAllDailyNotes(searchQuery: query);
});
