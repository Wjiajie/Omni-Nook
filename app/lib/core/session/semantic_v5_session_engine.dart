import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../domain/models/call_models.dart';
import '../../domain/models/provider_models.dart';
import '../cache/prompt_cache_optimizer.dart';
import '../protocol/o5_events.dart';
import '../protocol/o5_pcm_codec.dart';
import 'realtime_session_client.dart';

/// Full-duplex client targeting MiniCPM-o 5.5 (`semantic-v5` WebSocket).
///
/// Key protocol invariants (verified against `OpenBMB/CPM-o-Desktop` & ModelBest docs):
/// - Handshake carries ONLY `Authorization: Bearer <token>` (no subprotocol echo mismatch).
/// - `session.init` is wrapped in `payload` and specifies `decoding_policy: constrained_decoding`.
/// - `input.append` is gated strictly until `session.created` arrives.
/// - Uplink audio is exact 1.0s 16 kHz mono float32 LE base64 (`64,000` bytes).
/// - Downlink audio is 24 kHz mono float32 LE base64 -> PCM16 s16le.
/// - `audio` mode sends no `video_frames`; `omni` mode sends exactly 1 JPEG frame per unit.
/// - One-in-flight ACK flow control (`response.unit.committed`) protects server stability.
class SemanticV5SessionEngine implements RealtimeSessionClient {
  SemanticV5SessionEngine({
    WebSocketChannel Function(Uri uri, Map<String, dynamic> headers)?
    channelFactory,
    Future<Uint8List?> Function(String assetPath)? voiceAssetLoader,
    this.initTimeout = defaultInitTimeout,
  }) : _channelFactory = channelFactory ?? _defaultChannelFactory,
       _voiceAssetLoader = voiceAssetLoader ?? _defaultVoiceAssetLoader;

  static WebSocketChannel _defaultChannelFactory(
    Uri uri,
    Map<String, dynamic> headers,
  ) {
    return IOWebSocketChannel.connect(
      uri,
      headers: headers,
      pingInterval: const Duration(seconds: 15),
    );
  }

  static Future<Uint8List?> _defaultVoiceAssetLoader(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } catch (_) {
      return null;
    }
  }

  /// Bundled open-source 16 kHz mono PCM16 reference clips from OpenBMB/CPM-o-Desktop.
  static const Map<String, String> presetVoiceAssetPaths = <String, String>{
    'zh-female-bright': 'assets/voices/zh-female-bright.wav',
    'zh-female-calm': 'assets/voices/zh-female-calm.wav',
    'zh-male-young': 'assets/voices/zh-male-young.wav',
    'zh-male-deep': 'assets/voices/zh-male-deep.wav',
    'en-female': 'assets/voices/en-female.wav',
    'en-male': 'assets/voices/en-male.wav',
  };

  /// Minimal valid 1×1 black JPEG base64 fallback so `omni` mode always satisfies
  /// `video_frames.length == 1` even before the camera captures its first frame.
  static const String _fallbackBlackJpegBase64 =
      '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=';

  static const int _coldStartMaxQueuedUnits = 30;
  static const int _warmMaxQueuedUnits = 2;
  static const int _maxStartedInputIds = 64;
  static const Duration defaultInitTimeout = Duration(seconds: 15);

  final WebSocketChannel Function(Uri uri, Map<String, dynamic> headers)
  _channelFactory;
  final Future<Uint8List?> Function(String assetPath) _voiceAssetLoader;
  final Duration initTimeout;

  final StreamController<SessionInboundUpdate> _updates =
      StreamController<SessionInboundUpdate>.broadcast();

  final Queue<O5InputAppendEvent> _pendingUnits = Queue<O5InputAppendEvent>();
  final Map<int, String> _startedInputIds = <int, String>{};

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _socketSub;
  Timer? _reconnectTimer;
  Timer? _initTimeoutTimer;

  ProviderProfileConfig? _lastConfig;
  List<O5SystemSegment> _lastSegments = const <O5SystemSegment>[];
  List<O5ToolDefinition> _lastTools = const <O5ToolDefinition>[];
  String? _lastVideoFrame;
  String? _inFlightInputId;
  int? _inFlightStartedUnitIndex;
  String? _lastServerErrorCode;
  String? _lastServerErrorMessage;
  O5AudioBase64WavRef? _cachedPresetVoiceRef;
  bool _sentPresetVoiceAudio = false;
  bool _skipPresetVoiceAudio = false;

  bool _manualDisconnect = false;
  bool _fatalStopped = false;
  bool _switchingMode = false;
  bool _visionEnabled = false;
  bool _sessionReady = false;
  bool _sawQueued = false;
  bool _ackWarmed = false;
  bool _pendingForceListen = false;
  int _unitSeq = 0;
  int _reconnectAttempts = 0;

  @override
  AiProviderId get providerId => AiProviderId.minicpm;

  @override
  int get preferredInputSampleRate => 16000;

  @override
  int get preferredOutputSampleRate => 24000;

  @override
  int get audioUnitChunkBytes => 32000; // 1.0s @ 16kHz PCM16 mono -> 64,000B float32 LE

  @override
  bool get requiresContinuousAudioClock => true;

  @override
  Stream<SessionInboundUpdate> get updates => _updates.stream;

  /// Builds the canonical WebSocket URI, locking `mode=audio|omni` and optional `ref_audio_lang`.
  static Uri buildEffectiveUri(
    ProviderProfileConfig config, {
    required bool visionEnabled,
  }) {
    final rawUrl = config.realtimeUrl.trim().isNotEmpty
        ? config.realtimeUrl.trim()
        : AiProviderRegistry.minicpm.defaultRealtimeUrl;
    var parsed = Uri.parse(rawUrl);
    final params = Map<String, String>.from(parsed.queryParameters);
    if (parsed.host == 'platform.modelbest.cn') {
      parsed = parsed.replace(
        host: 'api.modelbest.cn',
        path: parsed.path.isEmpty ? '/v1/realtime' : parsed.path,
      );
      params.remove('duplex');
    } else if (params['duplex'] == '1') {
      params.remove('duplex');
    }
    params['mode'] = visionEnabled ? 'omni' : 'audio';

    final voice = config.realtimeVoice.trim();
    if (!params.containsKey('ref_audio_lang')) {
      params['ref_audio_lang'] = (voice == 'en' || voice.startsWith('en-'))
          ? 'en'
          : 'zh';
    }
    if (!params.containsKey('model') &&
        config.realtimeModel.trim().isNotEmpty) {
      params['model'] = config.realtimeModel.trim();
    }

    return parsed.replace(queryParameters: params);
  }

  /// Identifies non-recoverable auth, quota, model, or protocol errors that must not retry.
  static bool isFatalError({String? code, String? message, int? closeCode}) {
    const fatalCodes = <String>{
      'invalid_api_key',
      'unauthorized',
      'forbidden',
      'insufficient_quota',
      'insufficient_balance',
      'payment_required',
      'invalid_request',
      'invalid_request_error',
      'model_not_found',
      'protocol_error',
      'session_failed',
    };
    if (code != null && fatalCodes.contains(code.toLowerCase())) {
      return true;
    }

    const fatalCloseCodes = <int>{1008, 4001, 4002, 4003};
    if (closeCode != null && fatalCloseCodes.contains(closeCode)) {
      return true;
    }

    final text = (message ?? '').toLowerCase();
    if (text.isEmpty) return false;
    const fatalKeywords = <String>[
      '401',
      '402',
      '403',
      'http status code: 200',
      'http status code: 404',
      'unauthorized',
      'forbidden',
      'payment required',
      'invalid_api_key',
      'insufficient_quota',
      'insufficient_balance',
      'api 密钥',
      '余额',
      '积分不足',
      '额度不足',
      '未授权',
      '鉴权失败',
    ];
    return fatalKeywords.any(text.contains);
  }

  @override
  Future<void> connect({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required List<O5ToolDefinition> tools,
    bool enablePromptCaching = true,
  }) async {
    _manualDisconnect = false;
    _fatalStopped = false;
    _switchingMode = false;
    _visionEnabled = false;
    _lastConfig = config;
    // Preserve static prefix as first segment for server-side prefix caching.
    _lastSegments = <O5SystemSegment>[
      if (prompt.staticPrefix.trim().isNotEmpty)
        O5SystemTextSegment(prompt.staticPrefix.trim()),
      if (prompt.semiStaticContext.trim().isNotEmpty)
        O5SystemTextSegment(prompt.semiStaticContext.trim()),
      if (prompt.dynamicSuffix.trim().isNotEmpty)
        O5SystemTextSegment(prompt.dynamicSuffix.trim()),
    ];
    _lastTools = tools;
    _lastVideoFrame = null;
    _cachedPresetVoiceRef = null;
    _sentPresetVoiceAudio = false;
    _skipPresetVoiceAudio = false;
    _reconnectAttempts = 0;
    _unitSeq = 0;
    if (config.referenceVoicePath.trim().isEmpty) {
      final assetPath = presetVoiceAssetPaths[config.realtimeVoice.trim()];
      if (assetPath != null) {
        final wavBytes = await _voiceAssetLoader(assetPath);
        if (wavBytes != null && wavBytes.isNotEmpty) {
          _cachedPresetVoiceRef = O5AudioBase64WavRef(base64Encode(wavBytes));
        }
      }
    }
    await _openSocket();
  }

  /// Switches between `audio` and `omni` modes mid-call by cleanly reconnecting
  /// because ModelBest locks `mode` at WebSocket upgrade time.
  Future<void> setVisionMode(bool enabled) async {
    if (_visionEnabled == enabled) return;
    _visionEnabled = enabled;
    _lastVideoFrame = null;

    if (_manualDisconnect || _fatalStopped || _lastConfig == null) {
      return;
    }

    _switchingMode = true;
    try {
      _reconnectTimer?.cancel();
      await _socketSub?.cancel();
      _socketSub = null;
      if (_channel != null && _sessionReady) {
        try {
          _channel!.sink.add(const O5SessionCloseEvent().encode());
        } catch (_) {
          // Best-effort graceful close during mode switch.
        }
      }
      await _channel?.sink.close();
      _channel = null;
    } finally {
      _switchingMode = false;
    }
    await _openSocket();
  }

  Future<void> _openSocket() async {
    final config = _lastConfig;
    if (config == null || _manualDisconnect || _fatalStopped) return;

    _resetSessionState();

    _emit(
      SessionInboundUpdate(
        connectionState: _reconnectAttempts == 0
            ? CallConnectionState.connecting
            : CallConnectionState.reconnecting,
        statusBanner: _reconnectAttempts == 0
            ? '正在连接 MiniCPM-o 5.5（${_visionEnabled ? "音视频" : "纯语音"}）…'
            : '网络波动，正在自动重连（第 $_reconnectAttempts 次）…',
      ),
    );

    try {
      final uri = buildEffectiveUri(config, visionEnabled: _visionEnabled);
      final headers = <String, dynamic>{
        if (config.apiKey.trim().isNotEmpty)
          'Authorization': 'Bearer ${config.apiKey.trim()}',
      };
      final channel = _channelFactory(uri, headers);
      _channel = channel;
      await channel.ready;

      await _socketSub?.cancel();
      _socketSub = channel.stream.listen(
        _handleIncoming,
        onError: (Object error, StackTrace _) {
          if (_manualDisconnect || _fatalStopped || _switchingMode) return;
          final msg = '连接异常：$error';
          if (isFatalError(message: msg)) {
            _failFatally(msg);
          } else {
            _scheduleReconnect(msg);
          }
        },
        onDone: () {
          if (_manualDisconnect || _fatalStopped || _switchingMode) return;
          final closeCode = channel.closeCode;
          final closeReason = channel.closeReason?.trim();
          final detail = _composeDisconnectReason(
            closeCode: closeCode,
            closeReason: closeReason,
          );
          if (isFatalError(
            code: _lastServerErrorCode,
            message: _lastServerErrorMessage ?? closeReason,
            closeCode: closeCode,
          )) {
            _failFatally(detail);
          } else {
            _scheduleReconnect(detail);
          }
        },
      );

      // Immediately send session.init (do NOT wait for session.queue_done).
      // Ready-for-media stays false until server sends session.created.
      _sendInitEvent();
      _startInitTimeoutWatchdog();
      _emit(
        const SessionInboundUpdate(
          connectionState: CallConnectionState.connecting,
          statusBanner: '正在初始化 MiniCPM-o 5.5 会话…',
        ),
      );
    } catch (e) {
      final msg = '握手失败：$e';
      if (isFatalError(message: msg)) {
        _failFatally(msg);
      } else {
        _scheduleReconnect(msg);
      }
    }
  }

  void _resetSessionState() {
    _cancelInitTimeoutWatchdog();
    _sessionReady = false;
    _sawQueued = false;
    _ackWarmed = false;
    _inFlightInputId = null;
    _inFlightStartedUnitIndex = null;
    _lastServerErrorCode = null;
    _lastServerErrorMessage = null;
    _pendingUnits.clear();
    _startedInputIds.clear();
  }

  void _startInitTimeoutWatchdog() {
    _initTimeoutTimer?.cancel();
    _initTimeoutTimer = Timer(initTimeout, () {
      if (_manualDisconnect ||
          _fatalStopped ||
          _switchingMode ||
          _sessionReady) {
        return;
      }
      if (_sawQueued) {
        return;
      }
      _scheduleReconnect('初始化超时，未收到服务端就绪响应');
    });
  }

  void _cancelInitTimeoutWatchdog() {
    _initTimeoutTimer?.cancel();
    _initTimeoutTimer = null;
  }

  void _sendInitEvent() {
    final config = _lastConfig;
    final sink = _channel?.sink;
    if (config == null || sink == null) return;

    final customPath = config.referenceVoicePath.trim();
    final O5AudioRef? ttsPromptAudio;
    if (customPath.isNotEmpty) {
      ttsPromptAudio = O5AudioPathRef(customPath);
      _sentPresetVoiceAudio = false;
    } else if (!_skipPresetVoiceAudio && _cachedPresetVoiceRef != null) {
      ttsPromptAudio = _cachedPresetVoiceRef;
      _sentPresetVoiceAudio = true;
    } else {
      ttsPromptAudio = null;
      _sentPresetVoiceAudio = false;
    }

    final initEvent = O5SessionInitEvent(
      segments: _lastSegments,
      tools: _lastTools,
      inputMode: _visionEnabled ? 'omni' : 'audio',
      decodingPolicy: 'constrained_decoding',
      ttsPromptAudio: ttsPromptAudio,
    );
    sink.add(initEvent.encode());
  }

  bool _shouldDowngradePresetVoice(String? code, String? message) {
    if (!_sentPresetVoiceAudio || _skipPresetVoiceAudio || _sessionReady) {
      return false;
    }
    final combined = '${code ?? ''} ${message ?? ''}'.toLowerCase();
    return combined.contains('tts_prompt_audio') ||
        combined.contains('audio') ||
        combined.contains('unsupported') ||
        combined.contains('invalid_request');
  }

  Future<void> _downgradePresetVoiceAndReconnect() async {
    _skipPresetVoiceAudio = true;
    _sentPresetVoiceAudio = false;
    _switchingMode = true;
    try {
      _cancelInitTimeoutWatchdog();
      _reconnectTimer?.cancel();
      await _socketSub?.cancel();
      _socketSub = null;
      await _channel?.sink.close();
      _channel = null;
    } finally {
      _switchingMode = false;
    }
    _emit(
      const SessionInboundUpdate(
        connectionState: CallConnectionState.connecting,
        statusBanner: '当前服务端不支持自定义参考音色，已自动切回默认音色…',
      ),
    );
    await _openSocket();
  }

  String _composeDisconnectReason({int? closeCode, String? closeReason}) {
    final parts = <String>[];
    if (_lastServerErrorCode != null && _lastServerErrorCode!.isNotEmpty) {
      parts.add(_lastServerErrorCode!);
    }
    if (_lastServerErrorMessage != null &&
        _lastServerErrorMessage!.isNotEmpty) {
      parts.add(_lastServerErrorMessage!);
    } else if (closeReason != null && closeReason.isNotEmpty) {
      parts.add(closeReason);
    }
    if (closeCode != null) {
      parts.add('closeCode=$closeCode');
    }
    if (parts.isEmpty) {
      return '全双工连接已断开';
    }
    return '连接断开：${parts.join(" · ")}';
  }

  void _handleIncoming(dynamic message) {
    if (message is! String) return;
    try {
      final event = O5ServerEvent.parseRaw(message);
      switch (event) {
        case O5SessionReadyEvent():
          _cancelInitTimeoutWatchdog();
          _sessionReady = true;
          _reconnectAttempts = 0;
          _emit(
            const SessionInboundUpdate(
              connectionState: CallConnectionState.connected,
              readyForMedia: true,
            ),
          );
          _flushNextUnit();
        case O5SessionQueueEvent():
          if (event.phase == 'queued' || event.phase == 'update') {
            _sawQueued = true;
            _cancelInitTimeoutWatchdog();
            final pos = event.position != null
                ? '（当前第 ${event.position} 位）'
                : '';
            _emit(
              SessionInboundUpdate(
                connectionState: CallConnectionState.connecting,
                statusBanner: '面壁服务排队中$pos…',
              ),
            );
          } else if (event.phase == 'done' && _sawQueued && !_sessionReady) {
            _sawQueued = false;
            _sendInitEvent();
            _startInitTimeoutWatchdog();
          }
        case O5SessionClosedEvent():
          _lastServerErrorCode = event.reason;
          _lastServerErrorMessage = event.message ?? event.reason;
          final detail = event.message != null && event.message!.isNotEmpty
              ? '${event.reason}: ${event.message}'
              : event.reason;
          if (_shouldDowngradePresetVoice(event.reason, detail)) {
            unawaited(_downgradePresetVoiceAndReconnect());
            return;
          }
          if (isFatalError(code: event.reason, message: detail)) {
            _failFatally('会话被服务端关闭（$detail）');
          } else {
            _scheduleReconnect('会话已关闭（$detail）');
          }
        case O5UnitStartedEvent():
          _startedInputIds[event.unitIndex] = event.inputId ?? '';
          while (_startedInputIds.length > _maxStartedInputIds) {
            _startedInputIds.remove(_startedInputIds.keys.first);
          }
          if (event.inputId != null && event.inputId == _inFlightInputId) {
            _inFlightStartedUnitIndex = event.unitIndex;
          }
        case O5UnitCommittedEvent():
          final mappedId = _startedInputIds.remove(event.unitIndex);
          final resolvedId =
              (event.inputId != null && event.inputId!.isNotEmpty)
              ? event.inputId
              : mappedId;
          final matchesInFlight =
              _inFlightInputId != null &&
              (resolvedId == _inFlightInputId ||
                  (_inFlightStartedUnitIndex != null &&
                      event.unitIndex == _inFlightStartedUnitIndex));
          if (matchesInFlight) {
            _ackWarmed = true;
            _inFlightInputId = null;
            _inFlightStartedUnitIndex = null;
            _flushNextUnit();
          }
        case O5ResponseSpokenDeltaEvent():
          Uint8List? pcmBytes;
          if (event.audioBase64 != null && event.audioBase64!.isNotEmpty) {
            try {
              pcmBytes = O5PcmCodec.float32Base64ToPcm16(event.audioBase64!);
            } catch (_) {
              pcmBytes = null;
            }
          }
          if (event.text.isNotEmpty ||
              (pcmBytes != null && pcmBytes.isNotEmpty)) {
            _emit(
              SessionInboundUpdate(
                aiTextDelta: event.text.isNotEmpty ? event.text : null,
                aiPcmChunk: pcmBytes,
              ),
            );
          }
        case O5ResponseSpokenEndEvent():
          if (event.isTurnComplete) {
            _emit(const SessionInboundUpdate(aiTurnFinished: true));
          }
        case O5UserTranscriptEvent():
          if (event.text.trim().isNotEmpty) {
            _emit(SessionInboundUpdate(userTranscript: event.text.trim()));
          }
        case O5ToolCallDoneEvent():
          if (!event.isAborted) {
            _emit(SessionInboundUpdate(toolCall: event));
          }
        case O5ServerInterruptEvent():
          _emit(const SessionInboundUpdate(serverInterrupted: true));
        case O5ServerErrorEvent():
          _lastServerErrorCode = event.code;
          _lastServerErrorMessage = event.message;
          if (_shouldDowngradePresetVoice(event.code, event.message)) {
            unawaited(_downgradePresetVoiceAndReconnect());
            return;
          }
          final formatted = event.code != null && event.code!.isNotEmpty
              ? '[${event.code}] ${event.message}'
              : event.message;
          if (isFatalError(code: event.code, message: event.message)) {
            _failFatally('MiniCPM-o 服务拒绝：$formatted');
          } else {
            _emit(SessionInboundUpdate(errorMessage: formatted));
          }
        case O5ToolCallBeginEvent():
        case O5ToolCallDeltaEvent():
        case O5UnknownServerEvent():
          break;
      }
    } catch (e) {
      _emit(SessionInboundUpdate(errorMessage: '协议帧解析异常：$e'));
    }
  }

  void _failFatally(String reason) {
    if (_fatalStopped || _manualDisconnect) return;
    _fatalStopped = true;
    _cancelInitTimeoutWatchdog();
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    unawaited(_socketSub?.cancel());
    _socketSub = null;
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      unawaited(channel.sink.close());
    }
    _emit(
      SessionInboundUpdate(
        connectionState: CallConnectionState.error,
        errorMessage: reason,
      ),
    );
  }

  void _scheduleReconnect(String reason) {
    if (_manualDisconnect || _fatalStopped || _switchingMode) return;
    _cancelInitTimeoutWatchdog();
    _reconnectAttempts += 1;
    if (_reconnectAttempts > 5) {
      _fatalStopped = true;
      _emit(
        SessionInboundUpdate(
          connectionState: CallConnectionState.error,
          errorMessage: '$reason（已达最大重连次数，请检查网络、API Key 或账户积分）',
        ),
      );
      return;
    }
    final delaySec = math.min(16, math.pow(2, _reconnectAttempts - 1).toInt());
    _emit(
      SessionInboundUpdate(
        connectionState: CallConnectionState.reconnecting,
        statusBanner: '$reason（${delaySec}s 后重连）',
      ),
    );
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySec), _openSocket);
  }

  void _enqueueOrSendUnit(O5InputAppendEvent event) {
    final sink = _channel?.sink;
    if (_sessionReady && _inFlightInputId == null && sink != null) {
      _inFlightInputId = event.inputId;
      _inFlightStartedUnitIndex = null;
      sink.add(event.encode());
      return;
    }

    final maxCap = _ackWarmed ? _warmMaxQueuedUnits : _coldStartMaxQueuedUnits;
    _pendingUnits.addLast(event);
    while (_pendingUnits.length > maxCap) {
      _pendingUnits.removeFirst();
    }
  }

  void _flushNextUnit() {
    final sink = _channel?.sink;
    if (!_sessionReady || _inFlightInputId != null || sink == null) return;
    if (_pendingUnits.isEmpty) return;
    final next = _pendingUnits.removeFirst();
    _inFlightInputId = next.inputId;
    _inFlightStartedUnitIndex = null;
    sink.add(next.encode());
  }

  @override
  Future<void> sendAudioUnit({
    required Uint8List pcm16Mono16k,
    bool forceListen = false,
    String? jpegFrameBase64,
  }) async {
    if (_manualDisconnect || _fatalStopped) return;

    final normalizedPcm = O5PcmCodec.normalizeOneSecondPcm16(
      pcm16Mono16k,
      sampleRate: preferredInputSampleRate,
    );
    final float32Base64 = O5PcmCodec.pcm16ToFloat32Base64(normalizedPcm);

    List<String>? videoFrames;
    if (_visionEnabled) {
      if (jpegFrameBase64 != null && jpegFrameBase64.isNotEmpty) {
        _lastVideoFrame = jpegFrameBase64;
      }
      videoFrames = <String>[_lastVideoFrame ?? _fallbackBlackJpegBase64];
    }

    _unitSeq += 1;
    final inputId = 'unit_${_unitSeq.toString().padLeft(3, '0')}';
    final shouldForceListen = forceListen || _pendingForceListen;
    _pendingForceListen = false;

    final event = O5InputAppendEvent(
      inputId: inputId,
      audioBase64: float32Base64,
      sampleRate: preferredInputSampleRate,
      forceListen: shouldForceListen ? true : null,
      videoFrames: videoFrames,
    );
    _enqueueOrSendUnit(event);
  }

  @override
  Future<void> sendTextMessage(String text) async {
    final trimmed = text.trim();
    final sink = _channel?.sink;
    if (trimmed.isEmpty || sink == null || !_sessionReady) return;
    final event = O5InputStandaloneEvent(
      text: trimmed,
      origin: O5StandaloneOrigin.typed,
    );
    sink.add(event.encode());
  }

  @override
  Future<void> sendToolResult({
    required String toolCallId,
    required String result,
  }) async {
    final sink = _channel?.sink;
    if (sink == null || !_sessionReady) return;
    final event = O5InputToolResultEvent(
      toolCallId: toolCallId,
      result: result,
    );
    sink.add(event.encode());
  }

  @override
  Future<void> triggerBargeIn() async {
    _pendingForceListen = true;
  }

  @override
  Future<void> disconnect() async {
    _manualDisconnect = true;
    _cancelInitTimeoutWatchdog();
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final channel = _channel;
    if (channel != null && _sessionReady) {
      try {
        channel.sink.add(const O5SessionCloseEvent().encode());
      } catch (_) {
        // Ignore close-frame write failures.
      }
    }
    await _socketSub?.cancel();
    _socketSub = null;
    _channel = null;
    await channel?.sink.close();
    _resetSessionState();
    _emit(
      const SessionInboundUpdate(connectionState: CallConnectionState.idle),
    );
  }

  void _emit(SessionInboundUpdate update) {
    if (!_updates.isClosed) {
      _updates.add(update);
    }
  }

  Future<void> dispose() async {
    await disconnect();
    await _updates.close();
  }
}
