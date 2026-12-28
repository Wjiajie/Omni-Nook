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
import '../../core/plugins/nook_plugin_contract.dart';
import '../../core/plugins/plugin_registry.dart';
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
import '../../duflex/pcm_preroll_ring_buffer.dart';
import '../../duflex/voice_presence_detector.dart';
import '../../plugins/memory/hybrid_memory_engine.dart';
import '../../plugins/memory/memory_soul_plugin.dart';
import '../../plugins/memory/pet_soul_store.dart';
import '../../plugins/schedule/energy_schedule_plugin.dart';
import '../../plugins/schedule/native_calendar_bridge.dart';
import '../../plugins/scrapbook/scrapbook_plugin.dart';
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

final nativeCalendarBridgeProvider = Provider<NativeCalendarBridge>((Ref ref) {
  return NativeCalendarBridge();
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

// ── Plugin Microkernel & Core Plugins ────────────────────────────────────────

final petSoulStoreProvider = Provider<PetSoulStore>((Ref ref) {
  return PetSoulStore(database: ref.watch(appDatabaseProvider));
});

final hybridMemoryEngineProvider = Provider<HybridMemoryEngine>((Ref ref) {
  return HybridMemoryEngine(database: ref.watch(appDatabaseProvider));
});

final memorySoulPluginProvider = Provider<MemorySoulPlugin>((Ref ref) {
  return MemorySoulPlugin(
    soulStore: ref.watch(petSoulStoreProvider),
    memoryEngine: ref.watch(hybridMemoryEngineProvider),
  );
});

final scrapbookPluginProvider = Provider<ScrapbookPlugin>((Ref ref) {
  return ScrapbookPlugin(noteGenerator: ref.watch(dailyNoteGeneratorProvider));
});

final energySchedulePluginProvider = Provider<EnergySchedulePlugin>((Ref ref) {
  return EnergySchedulePlugin(
    database: ref.watch(appDatabaseProvider),
    calendarBridge: ref.watch(nativeCalendarBridgeProvider),
  );
});

final pluginRegistryProvider = Provider<NookPluginRegistry>((Ref ref) {
  final registry = NookPluginRegistry(
    database: ref.watch(appDatabaseProvider),
    agentBus: ref.watch(agentBusProvider),
    initialPlugins: <NookPlugin>[
      ref.watch(memorySoulPluginProvider),
      ref.watch(scrapbookPluginProvider),
      ref.watch(energySchedulePluginProvider),
    ],
  );
  ref.onDispose(registry.dispose);
  return registry;
});

class PluginEnabledStatesNotifier extends Notifier<Map<String, bool>> {
  StreamSubscription<Map<String, bool>>? _sub;

  @override
  Map<String, bool> build() {
    final registry = ref.watch(pluginRegistryProvider);
    _sub?.cancel();
    _sub = registry.enabledStatesStream.listen((Map<String, bool> next) {
      state = next;
    });
    ref.onDispose(() => _sub?.cancel());
    Future<void>.microtask(_hydrate);
    return registry.enabledStatesSnapshot;
  }

  Future<void> _hydrate() async {
    final registry = ref.read(pluginRegistryProvider);
    await registry.hydrate(_runtimeCtx());
    state = registry.enabledStatesSnapshot;
  }

  Future<void> togglePlugin(String pluginId, bool enabled) async {
    final registry = ref.read(pluginRegistryProvider);
    await registry.setPluginEnabled(
      pluginId: pluginId,
      enabled: enabled,
      ctx: _runtimeCtx(),
    );
    state = registry.enabledStatesSnapshot;
  }

  PluginRuntimeContext _runtimeCtx() {
    final settings = ref.read(settingsControllerProvider);
    return PluginRuntimeContext(
      database: ref.read(appDatabaseProvider),
      agentBus: ref.read(agentBusProvider),
      llmClient: ref.read(llmProviderClientProvider),
      settings: settings,
      activeAvatar: settings.defaultAvatar,
    );
  }
}

final pluginEnabledStatesProvider =
    NotifierProvider<PluginEnabledStatesNotifier, Map<String, bool>>(
      PluginEnabledStatesNotifier.new,
    );

final foregroundMemoryAssemblerProvider = Provider<ForegroundMemoryAssembler>((
  Ref ref,
) {
  return ForegroundMemoryAssembler(
    database: ref.watch(appDatabaseProvider),
    pluginRegistry: ref.watch(pluginRegistryProvider),
    agentBus: ref.watch(agentBusProvider),
    llmClient: ref.watch(llmProviderClientProvider),
  );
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

// ── Stage / Dual-Gesture Ambient Presence & Plugin Dialogue Controller ───────

@immutable
class StageUiState {
  const StageUiState({
    this.activeAvatar = AvatarSkinType.pet,
    this.avatarSnapshot = const AvatarRenderSnapshot(),
    this.connectionState = CallConnectionState.idle,
    this.presenceMode = PresenceMode.resting,
    this.presencePhase = PresencePhase.disconnected,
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
    this.autoCloseSecondsLeft = 0,
    this.cadenceSummary = '',
  });

  final AvatarSkinType activeAvatar;
  final AvatarRenderSnapshot avatarSnapshot;
  final CallConnectionState connectionState;
  final PresenceMode presenceMode;
  final PresencePhase presencePhase;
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
  final int autoCloseSecondsLeft;
  final String cadenceSummary;

  /// True whenever the pet is actively engaged (live dialogue or smart local sensing).
  bool get isPresenceEngaged => presenceMode != PresenceMode.resting;

  /// True whenever a cloud realtime WebSocket session is active/connecting.
  bool get isCallActive =>
      connectionState == CallConnectionState.connected ||
      connectionState == CallConnectionState.connecting ||
      connectionState == CallConnectionState.reconnecting;

  StageUiState copyWith({
    AvatarSkinType? activeAvatar,
    AvatarRenderSnapshot? avatarSnapshot,
    CallConnectionState? connectionState,
    PresenceMode? presenceMode,
    PresencePhase? presencePhase,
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
    int? autoCloseSecondsLeft,
    String? cadenceSummary,
  }) {
    return StageUiState(
      activeAvatar: activeAvatar ?? this.activeAvatar,
      avatarSnapshot: avatarSnapshot ?? this.avatarSnapshot,
      connectionState: connectionState ?? this.connectionState,
      presenceMode: presenceMode ?? this.presenceMode,
      presencePhase: presencePhase ?? this.presencePhase,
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
      autoCloseSecondsLeft: autoCloseSecondsLeft ?? this.autoCloseSecondsLeft,
      cadenceSummary: cadenceSummary ?? this.cadenceSummary,
    );
  }
}

class StageController extends Notifier<StageUiState> {
  final Uuid _uuid = const Uuid();
  final CameraFrameSampler _frameSampler = CameraFrameSampler();
  final AudioTrafficOptimizer _audioOptimizer = AudioTrafficOptimizer();
  final PcmPrerollRingBuffer _prerollBuffer = PcmPrerollRingBuffer();
  final VoicePresenceDetector _vadDetector = VoicePresenceDetector();

  RealtimeSessionClient? _session;
  StreamSubscription<SessionInboundUpdate>? _sessionSub;
  StreamSubscription<NativeAudioFrameEvent>? _audioSub;
  StreamSubscription<BusMessage>? _busSub;

  Timer? _durationTimer;
  Timer? _interruptPulseTimer;
  Timer? _autoCloseTicker;
  Timer? _smartSensingIdleTimer;
  CameraController? _cameraController;
  List<CameraDescription> _availableCameras = const <CameraDescription>[];
  int _selectedCameraIndex = 0;

  String? _activeConversationId;
  DateTime? _conversationStartedAt;
  final StringBuffer _currentAiBuffer = StringBuffer();
  final BytesBuilder _uplinkPcmBuffer = BytesBuilder(copy: false);
  String _lastUserUtteranceForEval = '';
  String? _latestCameraFrameBase64;
  DateTime _lastBargeInAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? _autoCloseStartedAt;
  Duration _autoCloseTotalDuration = const Duration(seconds: 6);
  bool _capturingCameraFrame = false;
  bool _sessionReadyForMedia = false;
  bool _liveSubtitleIsStatusBanner = false;
  bool _openingCloudForSmartTurn = false;

  CameraController? get cameraController => _cameraController;

  @override
  StageUiState build() {
    final settings = ref.read(settingsControllerProvider);
    ref.listen<AppSettings>(settingsControllerProvider, (prev, next) {
      if (prev?.defaultAvatar != next.defaultAvatar &&
          !state.isPresenceEngaged) {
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
      _autoCloseTicker?.cancel();
      _smartSensingIdleTimer?.cancel();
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
    final registry = ref.read(pluginRegistryProvider);
    final card = router.mapBusMessageToCard(message, pluginRegistry: registry);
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

  void setLongPressHoldProgress(double progress) {
    state = state.copyWith(
      avatarSnapshot: state.avatarSnapshot.copyWith(
        longPressHoldProgress: progress.clamp(0.0, 1.0),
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

  /// Legacy alias kept for compatibility -> Gesture 1 (Continuous Dialogue).
  Future<void> startCall() => startContinuousDialogue();

  /// Legacy alias kept for compatibility -> Disconnect & Rest (0 cost).
  Future<void> hangUp() => stopToResting();

  /// Gesture 1 (Short-Pet / Tap): Starts an open-ended Continuous Dialogue Mode
  /// (no hard 60s limit) until the user taps to stop/nap.
  Future<void> startContinuousDialogue() async {
    if (state.presenceMode == PresenceMode.continuousDialogue &&
        state.isCallActive) {
      return;
    }
    if (state.presenceMode == PresenceMode.smartAutoEnd) {
      await stopToResting(silentNotice: true);
    }

    if (!await _validateCredentialsAndMic()) return;

    _vadDetector.resetSession();
    _prerollBuffer.clear();
    _cancelAutoCloseCountdown();

    state = state.copyWith(
      presenceMode: PresenceMode.continuousDialogue,
      presencePhase: PresencePhase.connecting,
      avatarSnapshot: state.avatarSnapshot.copyWith(
        presenceMode: PresenceMode.continuousDialogue,
        presencePhase: PresencePhase.connecting,
        autoCloseProgress: 0.0,
        longPressHoldProgress: 0.0,
      ),
    );

    await _openCloudSession(
      mode: PresenceMode.continuousDialogue,
      flushPreroll: false,
    );
  }

  /// Gesture 2 (Long-Press Pet): Starts Smart Auto-End Presence Mode (Plan A).
  /// Begins in **local on-device sensing** (0 cloud WebSocket, 0 token cost),
  /// keeps a 500ms pre-roll PCM ring buffer, connects the instant human speech
  /// onset is confirmed, analyzes user pause cadence, and automatically closes
  /// the cloud connection once the turn concludes.
  Future<void> startSmartAutoEndPresence() async {
    if (state.presenceMode == PresenceMode.smartAutoEnd &&
        state.presencePhase != PresencePhase.disconnected) {
      return;
    }
    if (state.isCallActive) {
      await stopToResting(silentNotice: true);
    }

    if (!await _validateCredentialsAndMic()) return;

    final settings = ref.read(settingsControllerProvider);
    final realtimeConfig = settings.activeRealtimeConfig;
    final probeClient = ref
        .read(realtimeSessionRegistryProvider)
        .createFor(realtimeConfig.providerId);

    _vadDetector.resetSession();
    _prerollBuffer.clear();
    _uplinkPcmBuffer.clear();
    _audioOptimizer.reset();
    _cancelAutoCloseCountdown();
    _openingCloudForSmartTurn = false;

    final aecBridge = ref.read(nativeAecBridgeProvider);
    await _audioSub?.cancel();
    _audioSub = aecBridge.events.listen(_handleNativeAudioEvent);
    final hardwareStarted = await aecBridge.startCallAudio(
      inputSampleRate: probeClient.preferredInputSampleRate,
      playbackSampleRate: probeClient.preferredOutputSampleRate,
      speakerphone: state.isSpeakerphone,
    );

    final cadence = _vadDetector.computeCadenceSnapshot(
      requiresContinuousAudioClock: probeClient.requiresContinuousAudioClock,
    );

    state = state.copyWith(
      presenceMode: PresenceMode.smartAutoEnd,
      presencePhase: PresencePhase.sensingLocal,
      connectionState: CallConnectionState.idle,
      aecHardwareActive: hardwareStarted,
      liveSubtitle: '',
      cadenceSummary:
          '已开启智能感应 · 开口即连，说完约 ${cadence.recommendedAutoEndDelay.inSeconds}s 自动断开省流',
      avatarSnapshot: state.avatarSnapshot.copyWith(
        state: AvatarVisualState.idle,
        presenceMode: PresenceMode.smartAutoEnd,
        presencePhase: PresencePhase.sensingLocal,
        autoCloseProgress: 0.0,
        longPressHoldProgress: 0.0,
      ),
      clearNotice: true,
    );

    // If user stays completely quiet for 25s in local sensing without speaking,
    // gracefully release the microphone too so battery & media audio stay spotless.
    _armSmartSensingIdleTimeout();
  }

  /// Immediately disconnects any cloud session, stops microphone capture, and
  /// returns the pet to the unmistakable zero-cost Resting/Nap visual state.
  Future<void> stopToResting({
    bool silentNotice = false,
    String? autoDisconnectReason,
  }) async {
    _durationTimer?.cancel();
    _durationTimer = null;
    _cancelAutoCloseCountdown();
    _smartSensingIdleTimer?.cancel();
    _smartSensingIdleTimer = null;
    _sessionReadyForMedia = false;
    _openingCloudForSmartTurn = false;
    _liveSubtitleIsStatusBanner = false;
    _prerollBuffer.clear();
    _uplinkPcmBuffer.clear();
    await _disableCameraInternal();

    await ref.read(nativeAecBridgeProvider).stopCallAudio();
    await _audioSub?.cancel();
    _audioSub = null;

    await _session?.disconnect();
    await _sessionSub?.cancel();
    _sessionSub = null;
    _session = null;

    if (_currentAiBuffer.isNotEmpty) {
      final partial = _currentAiBuffer.toString().trim();
      _currentAiBuffer.clear();
      if (partial.isNotEmpty) {
        await _persistTranscript(TranscriptRole.assistant, partial);
      }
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
      presenceMode: PresenceMode.resting,
      presencePhase: PresencePhase.disconnected,
      isMuted: false,
      liveSubtitle: '',
      autoCloseSecondsLeft: 0,
      cadenceSummary: '',
      avatarSnapshot: state.avatarSnapshot.copyWith(
        state: state.avatarSnapshot.isBackgroundWorking
            ? AvatarVisualState.backgroundWorking
            : AvatarVisualState.idle,
        presenceMode: PresenceMode.resting,
        presencePhase: PresencePhase.disconnected,
        userAudioLevel: 0.0,
        aiAudioLevel: 0.0,
        isReconnecting: false,
        interruptPulse: 0.0,
        autoCloseProgress: 0.0,
        longPressHoldProgress: 0.0,
      ),
    );

    if (!silentNotice && autoDisconnectReason != null) {
      ref
          .read(agentBusProvider)
          .publish(
            BusMessage(
              id: _uuid.v4(),
              topic: BusTopics.presenceAutoDisconnected,
              priority: BusPriority.normal,
              summary: autoDisconnectReason,
              source: 'cerebellum',
            ),
          );
    }
  }

  Future<bool> _validateCredentialsAndMic() async {
    final settings = ref.read(settingsControllerProvider);
    final realtimeConfig = settings.activeRealtimeConfig;
    if (!realtimeConfig.hasRealtimeCredentials) {
      state = state.copyWith(
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '尚未配置 ${realtimeConfig.descriptor.displayName}',
          subtitle: '请前往设置页填写真实 API 密钥后再唤醒对话。',
          type: StageNoticeType.error,
        ),
      );
      return false;
    }

    final micGranted = await _requestPermissionSafely(Permission.microphone);
    if (!micGranted) {
      state = state.copyWith(
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '需要麦克风权限',
          subtitle: '请在系统设置中允许麦克风访问以和虚拟宠物自然语音交流。',
          type: StageNoticeType.error,
        ),
      );
      return false;
    }
    return true;
  }

  Future<void> _openCloudSession({
    required PresenceMode mode,
    required bool flushPreroll,
  }) async {
    final settings = ref.read(settingsControllerProvider);
    final realtimeConfig = settings.activeRealtimeConfig;
    final convId = _uuid.v4();
    final now = DateTime.now();
    _activeConversationId = convId;
    _conversationStartedAt = now;
    _currentAiBuffer.clear();
    _audioOptimizer.reset();
    _sessionReadyForMedia = false;
    _liveSubtitleIsStatusBanner = true;

    state = state.copyWith(
      connectionState: CallConnectionState.connecting,
      presenceMode: mode,
      presencePhase: PresencePhase.connecting,
      callDurationSec: 0,
      silenceSavingsPercent: 0,
      liveSubtitle: '正在唤醒 ${realtimeConfig.descriptor.displayName}…',
      avatarSnapshot: state.avatarSnapshot.copyWith(
        state: AvatarVisualState.thinking,
        presenceMode: mode,
        presencePhase: PresencePhase.connecting,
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
      final bundle = await assembler.buildSessionBundle(
        activeAvatar: state.activeAvatar,
        settings: settings,
        conversationId: convId,
        latestCameraFrameBase64: _latestCameraFrameBase64,
      );

      final client = ref
          .read(realtimeSessionRegistryProvider)
          .createFor(realtimeConfig.providerId);
      _session = client;

      await _sessionSub?.cancel();
      _sessionSub = client.updates.listen(_handleSessionUpdate);

      if (!ref.read(nativeAecBridgeProvider).isRunning) {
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
                  subtitle: audioErr ?? '请确认已授予麦克风权限并重新唤醒。',
                  type: StageNoticeType.error,
                )
              : state.activeNotice,
        );
      }

      if (flushPreroll && !_prerollBuffer.isEmpty) {
        _uplinkPcmBuffer.add(_prerollBuffer.drain());
      }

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
        prompt: bundle.prompt,
        tools: bundle.tools,
        enablePromptCaching: settings.enablePromptCaching,
      );
    } catch (e) {
      state = state.copyWith(
        connectionState: CallConnectionState.error,
        presencePhase: PresencePhase.error,
        avatarSnapshot: state.avatarSnapshot.copyWith(
          presencePhase: PresencePhase.error,
        ),
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '唤醒连接失败',
          subtitle: '$e',
          type: StageNoticeType.error,
        ),
      );
    }
  }

  void _armSmartSensingIdleTimeout() {
    _smartSensingIdleTimer?.cancel();
    _smartSensingIdleTimer = Timer(const Duration(seconds: 25), () {
      if (state.presenceMode == PresenceMode.smartAutoEnd &&
          state.presencePhase == PresencePhase.sensingLocal) {
        unawaited(
          stopToResting(autoDisconnectReason: '长时间未检测到开口，已自动退回小憩态（全程 0 云端消耗）。'),
        );
      }
    });
  }

  void _startAutoCloseCountdown() {
    if (state.presenceMode != PresenceMode.smartAutoEnd ||
        !state.isCallActive) {
      return;
    }
    final continuousClock = _session?.requiresContinuousAudioClock ?? false;
    final cadence = _vadDetector.computeCadenceSnapshot(
      requiresContinuousAudioClock: continuousClock,
    );
    _autoCloseTotalDuration = cadence.recommendedAutoEndDelay;
    _autoCloseStartedAt = DateTime.now();

    state = state.copyWith(
      presencePhase: PresencePhase.autoClosing,
      autoCloseSecondsLeft: _autoCloseTotalDuration.inSeconds,
      cadenceSummary:
          '根据你的停顿节奏（均值 ${cadence.avgPauseMs}ms），无新输入将在 ${_autoCloseTotalDuration.inSeconds}s 后自动断开省流',
      avatarSnapshot: state.avatarSnapshot.copyWith(
        presencePhase: PresencePhase.autoClosing,
        autoCloseProgress: 0.02,
      ),
    );

    _autoCloseTicker?.cancel();
    _autoCloseTicker = Timer.periodic(const Duration(milliseconds: 120), (_) {
      final started = _autoCloseStartedAt;
      if (started == null ||
          state.presenceMode != PresenceMode.smartAutoEnd ||
          state.presencePhase != PresencePhase.autoClosing) {
        _cancelAutoCloseCountdown();
        return;
      }
      final elapsedMs = DateTime.now().difference(started).inMilliseconds;
      final totalMs = _autoCloseTotalDuration.inMilliseconds;
      final progress = (elapsedMs / totalMs).clamp(0.0, 1.0);
      final leftSec = ((totalMs - elapsedMs) / 1000).ceil().clamp(0, 99);

      if (progress >= 1.0) {
        _cancelAutoCloseCountdown();
        unawaited(
          stopToResting(autoDisconnectReason: '评估本轮交流已自然结束，已自动断开云端连接并停止扣费。'),
        );
      } else {
        state = state.copyWith(
          autoCloseSecondsLeft: leftSec,
          avatarSnapshot: state.avatarSnapshot.copyWith(
            presencePhase: PresencePhase.autoClosing,
            autoCloseProgress: progress,
          ),
        );
      }
    });
  }

  void _cancelAutoCloseCountdown() {
    _autoCloseTicker?.cancel();
    _autoCloseTicker = null;
    _autoCloseStartedAt = null;
    if (state.presencePhase == PresencePhase.autoClosing) {
      state = state.copyWith(
        presencePhase: PresencePhase.activeLive,
        autoCloseSecondsLeft: 0,
        avatarSnapshot: state.avatarSnapshot.copyWith(
          presencePhase: PresencePhase.activeLive,
          autoCloseProgress: 0.0,
        ),
      );
    }
  }

  void _handleNativeAudioEvent(NativeAudioFrameEvent event) {
    if (!state.isPresenceEngaged) return;

    final userRms = state.isMuted ? 0.0 : event.userRms;
    final pcm = event.pcm16Chunk;

    // ── Smart Mode Local-Only Sensing (0 cloud cost until human voice onset) ──
    if (state.presenceMode == PresenceMode.smartAutoEnd &&
        state.presencePhase == PresencePhase.sensingLocal) {
      if (pcm != null && pcm.isNotEmpty && !state.isMuted) {
        _prerollBuffer.append(pcm);
        final vad = _vadDetector.analyzePcm16(pcm);
        state = state.copyWith(
          audioRoute: event.route ?? state.audioRoute,
          aecHardwareActive: event.aecEnabled,
          avatarSnapshot: state.avatarSnapshot.copyWith(
            userAudioLevel: vad.isHumanSpeech ? userRms : userRms * 0.2,
            state: vad.isHumanSpeech
                ? AvatarVisualState.listening
                : AvatarVisualState.idle,
          ),
        );
        if (vad.speechOnsetConfirmed && !_openingCloudForSmartTurn) {
          _openingCloudForSmartTurn = true;
          _smartSensingIdleTimer?.cancel();
          unawaited(
            _openCloudSession(
              mode: PresenceMode.smartAutoEnd,
              flushPreroll: true,
            ),
          );
        }
      }
      return;
    }

    if (!state.isCallActive) return;

    // Analyze human speech cadence even during live turns to cancel auto-close
    // immediately if the user resumes speaking.
    VadFrameAssessment? vad;
    if (pcm != null && pcm.isNotEmpty && !state.isMuted) {
      vad = _vadDetector.analyzePcm16(pcm);
      if (vad.isHumanSpeech &&
          state.presencePhase == PresencePhase.autoClosing) {
        _cancelAutoCloseCountdown();
      }
    }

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
          if (frame != null) {
            _latestCameraFrameBase64 = frame;
          }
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
      _openingCloudForSmartTurn = false;
      // Flush any pre-roll audio accumulated while handshake was in progress.
      if (_uplinkPcmBuffer.isNotEmpty && _session != null) {
        final preBytes = _uplinkPcmBuffer.takeBytes();
        if (preBytes.isNotEmpty) {
          unawaited(_session!.sendAudioUnit(pcm16Mono16k: preBytes));
        }
      }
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
        _cancelAutoCloseCountdown();
        unawaited(_disableCameraInternal());
        unawaited(ref.read(nativeAecBridgeProvider).stopCallAudio());
      }

      final nextPhase = switch (conn) {
        CallConnectionState.connected =>
          state.presencePhase == PresencePhase.autoClosing
              ? PresencePhase.autoClosing
              : PresencePhase.activeLive,
        CallConnectionState.connecting => PresencePhase.connecting,
        CallConnectionState.reconnecting => PresencePhase.reconnecting,
        CallConnectionState.error => PresencePhase.error,
        CallConnectionState.idle => PresencePhase.disconnected,
      };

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
        presencePhase: nextPhase,
        presenceMode: conn == CallConnectionState.idle
            ? PresenceMode.resting
            : state.presenceMode,
        liveSubtitle: nextSubtitle,
        avatarSnapshot: state.avatarSnapshot.copyWith(
          isReconnecting: reconnecting,
          presencePhase: nextPhase,
          presenceMode: conn == CallConnectionState.idle
              ? PresenceMode.resting
              : state.presenceMode,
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
      _cancelAutoCloseCountdown();
      unawaited(ref.read(nativeAecBridgeProvider).flushPlaybackBuffer());
      _applyInterruptVisualPulse();
    }

    if (update.userTranscript != null && update.userTranscript!.isNotEmpty) {
      _cancelAutoCloseCountdown();
      _lastUserUtteranceForEval = update.userTranscript!;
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
      _cancelAutoCloseCountdown();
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
      _cancelAutoCloseCountdown();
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

      // Run T2 Sidecar Co-Processor & Plugin Evaluators asynchronously.
      if (_lastUserUtteranceForEval.isNotEmpty) {
        final userTurn = _lastUserUtteranceForEval;
        _lastUserUtteranceForEval = '';
        unawaited(_runSidecarEvaluators(userTurn, finishedText));
      }

      // In Smart Auto-End mode, start adaptive cadence closing countdown!
      if (state.presenceMode == PresenceMode.smartAutoEnd &&
          state.isCallActive) {
        _startAutoCloseCountdown();
      }
    }

    if (update.toolCall != null) {
      unawaited(_handleToolCall(update.toolCall!));
    }

    if (update.errorMessage != null && update.errorMessage!.isNotEmpty) {
      state = state.copyWith(
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '连接提示',
          subtitle: update.errorMessage!,
          type: StageNoticeType.error,
        ),
      );
    }
  }

  Future<void> _handleToolCall(O5ToolCallDoneEvent toolCall) async {
    final registry = ref.read(pluginRegistryProvider);
    final result = await registry.dispatchToolCall(
      toolName: toolCall.name,
      argsRawJson: toolCall.argsRaw,
      ctx: _buildPluginRuntimeContext(),
    );
    await _session?.sendToolResult(
      toolCallId: toolCall.toolCallId,
      result: result.spokenAck,
    );
  }

  Future<void> _runSidecarEvaluators(
    String userText,
    String assistantText,
  ) async {
    final registry = ref.read(pluginRegistryProvider);
    final snapshot = ConversationEvalSnapshot(
      dateKey: DailyNoteGenerator.todayDateKey(),
      userText: userText,
      assistantText: assistantText,
      conversationId: _activeConversationId,
      recentTranscript: state.transcript.length > 8
          ? state.transcript.sublist(state.transcript.length - 8)
          : state.transcript,
      hadCameraFrame: state.isCameraEnabled,
    );
    await registry.runSidecarTurnPipeline(
      snapshot: snapshot,
      ctx: _buildPluginRuntimeContext(),
    );
  }

  Future<bool> approveScheduleProposal(String proposalId) async {
    final applied = await ref
        .read(energySchedulePluginProvider)
        .applyRebalanceProposal(proposalId);
    if (applied) {
      state = state.copyWith(
        activeNotice: StageCardNotice(
          id: _uuid.v4(),
          title: '已采纳能量日程重排',
          subtitle: '非紧急任务已顺延明天，并为你预留了喘息时间块。',
          type: StageNoticeType.info,
          pluginId: EnergySchedulePlugin.pluginId,
        ),
      );
    }
    return applied;
  }

  PluginRuntimeContext _buildPluginRuntimeContext() {
    return PluginRuntimeContext(
      database: ref.read(appDatabaseProvider),
      agentBus: ref.read(agentBusProvider),
      llmClient: ref.read(llmProviderClientProvider),
      settings: ref.read(settingsControllerProvider),
      activeAvatar: state.activeAvatar,
      conversationId: _activeConversationId,
      latestCameraFrameBase64: _latestCameraFrameBase64,
    );
  }

  /// Immediate <150ms barge-in feedback: flushes native audio playback queue,
  /// signals provider interrupt suppression, and snaps avatar to Interrupted -> Listening.
  Future<void> triggerBargeIn() async {
    _cancelAutoCloseCountdown();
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
            subtitle: '在设置页填入真实密钥后再发送文字指令。',
            type: StageNoticeType.error,
          ),
        );
        return;
      }
      await startContinuousDialogue();
    } else if (state.avatarSnapshot.state == AvatarVisualState.speaking) {
      await triggerBargeIn();
    }

    _cancelAutoCloseCountdown();
    _lastUserUtteranceForEval = text;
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
          title: '${activeDesc.shortName} 暂不支持实时视频流',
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
        _latestCameraFrameBase64 = encoded;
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
        // Ignore stream shutdown errors during rest transition.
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

// ── Daily Notes & Plugin Data Streams ────────────────────────────────────────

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

final activeUserFactsStreamProvider = StreamProvider<List<UserFact>>((Ref ref) {
  return ref.watch(appDatabaseProvider).watchActiveUserFacts();
});

final recentEpisodicMemoriesStreamProvider =
    StreamProvider<List<EpisodicMemory>>((Ref ref) {
      return ref.watch(appDatabaseProvider).watchRecentEpisodicMemories();
    });

final todayEnergyLogStreamProvider = StreamProvider<EnergyLog?>((Ref ref) {
  final today = DailyNoteGenerator.todayDateKey();
  return ref.watch(appDatabaseProvider).watchLatestEnergyLogForDate(today);
});

final todayScheduleBlocksStreamProvider = StreamProvider<List<ScheduleBlock>>((
  Ref ref,
) {
  final today = DailyNoteGenerator.todayDateKey();
  return ref.watch(appDatabaseProvider).watchScheduleBlocksForDate(today);
});

final scrapbookMomentsForDateProvider =
    StreamProvider.family<List<ScrapbookMoment>, String>((
      Ref ref,
      String dateKey,
    ) {
      return ref
          .watch(appDatabaseProvider)
          .watchScrapbookMomentsForDate(dateKey);
    });
