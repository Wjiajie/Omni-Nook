import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../domain/models/call_models.dart';
import '../../domain/models/provider_models.dart';
import '../cache/prompt_cache_optimizer.dart';
import '../protocol/o5_events.dart';
import 'doubao_binary_protocol.dart';
import 'realtime_session_client.dart';

/// Volcengine Doubao Realtime Speech V3 engine (`volc.speech.dialog`).
/// Lifecycle: StartConnection(1) -> ConnectionStarted(50) ->
/// StartSession(100) -> SessionStarted(150) -> TaskRequest(200) stream.
class DoubaoRealtimeSessionEngine implements RealtimeSessionClient {
  DoubaoRealtimeSessionEngine({
    WebSocketChannel Function(Uri uri, Map<String, dynamic> headers)?
    channelFactory,
    PromptCacheOptimizer? cacheOptimizer,
  }) : _channelFactory = channelFactory ?? _defaultChannelFactory,
       _cacheOptimizer = cacheOptimizer ?? PromptCacheOptimizer();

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

  final WebSocketChannel Function(Uri uri, Map<String, dynamic> headers)
  _channelFactory;
  final PromptCacheOptimizer _cacheOptimizer;
  final Uuid _uuid = const Uuid();

  final StreamController<SessionInboundUpdate> _updates =
      StreamController<SessionInboundUpdate>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _socketSub;
  Timer? _reconnectTimer;

  ProviderProfileConfig? _lastConfig;
  StructuredPromptPayload? _lastPrompt;
  List<O5ToolDefinition> _lastTools = const <O5ToolDefinition>[];
  String _sessionId = '';
  bool _manualDisconnect = false;
  bool _sessionReady = false;
  int _reconnectAttempts = 0;

  @override
  AiProviderId get providerId => AiProviderId.doubao;

  @override
  int get preferredInputSampleRate => 16000;

  @override
  int get preferredOutputSampleRate => 24000;

  @override
  int get audioUnitChunkBytes => 6400; // 200ms @ 16kHz PCM16 mono

  @override
  bool get requiresContinuousAudioClock => false;

  @override
  Stream<SessionInboundUpdate> get updates => _updates.stream;

  @override
  Future<void> connect({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required List<O5ToolDefinition> tools,
    bool enablePromptCaching = true,
  }) async {
    _manualDisconnect = false;
    _lastConfig = config;
    _lastPrompt = prompt;
    _lastTools = tools;
    _reconnectAttempts = 0;
    await _openSocket();
  }

  Future<void> _openSocket() async {
    final config = _lastConfig;
    if (config == null) return;

    _sessionReady = false;
    _sessionId = _uuid.v4();

    _emit(
      SessionInboundUpdate(
        connectionState: _reconnectAttempts == 0
            ? CallConnectionState.connecting
            : CallConnectionState.reconnecting,
        statusBanner: _reconnectAttempts == 0
            ? '正在连接豆包实时语音 (V3)…'
            : '豆包连接波动，正在自动重连（第 $_reconnectAttempts 次）…',
      ),
    );

    try {
      final rawUrl = config.realtimeUrl.trim().isNotEmpty
          ? config.realtimeUrl.trim()
          : AiProviderRegistry.doubao.defaultRealtimeUrl;
      final uri = Uri.parse(rawUrl);
      final headers = <String, dynamic>{
        'X-Api-App-ID': config.realtimeAppId.trim(),
        'X-Api-Access-Key': config.effectiveRealtimeAccessKey,
        'X-Api-Resource-Id': config.effectiveRealtimeResourceId,
        'X-Api-App-Key': config.effectiveRealtimeAppKey,
        'X-Api-Connect-Id': _uuid.v4(),
      };

      final channel = _channelFactory(uri, headers);
      _channel = channel;
      await channel.ready;

      // Send StartConnection(1)
      channel.sink.add(
        DoubaoBinaryProtocol.encodeJsonEvent(
          eventId: DoubaoBinaryProtocol.evtStartConnection,
        ),
      );

      await _socketSub?.cancel();
      _socketSub = channel.stream.listen(
        _handleIncoming,
        onError: (Object error, StackTrace _) {
          _scheduleReconnect('豆包实时连接错误：$error');
        },
        onDone: () {
          if (!_manualDisconnect) {
            _scheduleReconnect('豆包实时连接已断开');
          }
        },
      );
    } catch (e) {
      _scheduleReconnect('豆包实时握手失败：$e');
    }
  }

  void _sendStartSession() {
    final config = _lastConfig;
    final prompt = _lastPrompt;
    final sink = _channel?.sink;
    if (config == null || prompt == null || sink == null) return;

    final speaker = config.realtimeVoice.trim().isNotEmpty
        ? config.realtimeVoice.trim()
        : AiProviderRegistry.doubao.defaultRealtimeVoice;
    final systemRole = prompt.toCombinedSystemInstructions();
    final toolHint = _lastTools.isEmpty
        ? ''
        : '\n\n可用插件能力（后端协处理器会在需要时自动执行，请自然口头回应即可）：'
              '${_lastTools.map((O5ToolDefinition t) => t.name).join("、")}';

    final payload = <String, Object?>{
      'asr': <String, Object?>{
        'extra': <String, Object?>{
          'end_smooth_window_ms': 1500,
          'enable_custom_vad': true,
          'enable_asr_twopass': true,
        },
      },
      'tts': <String, Object?>{
        'speaker': speaker,
        'audio_config': <String, Object?>{
          'channel': 1,
          'format': 'pcm_s16le',
          'sample_rate': preferredOutputSampleRate,
        },
      },
      'dialog': <String, Object?>{
        'bot_name': 'Omni-Nook',
        'system_role': '$systemRole$toolHint',
        'speaking_style': '语气温暖自然、像朋友打电话一样简短口语回应。',
        'dialog_id': _uuid.v4(),
        'extra': <String, Object?>{
          'strict_audit': false,
          'input_mod': 'keep_alive',
        },
      },
    };

    sink.add(
      DoubaoBinaryProtocol.encodeJsonEvent(
        eventId: DoubaoBinaryProtocol.evtStartSession,
        sessionId: _sessionId,
        payload: payload,
      ),
    );
  }

  void _handleIncoming(dynamic message) {
    if (message is! List<int>) return;
    final bytes = message is Uint8List ? message : Uint8List.fromList(message);
    final frame = DoubaoBinaryProtocol.decodeServerFrame(bytes);
    if (frame == null) return;
    _processDecodedFrame(frame);
  }

  @visibleForTesting
  void processDecodedFrameForTest(DoubaoDecodedFrame frame) {
    _processDecodedFrame(frame);
  }

  void _processDecodedFrame(DoubaoDecodedFrame frame) {
    if (frame.messageType == DoubaoBinaryProtocol.serverErrorResponse) {
      final msg =
          frame.jsonPayload?['message']?.toString() ??
          frame.jsonPayload?['error']?.toString() ??
          'code=${frame.errorCode}';
      _emit(SessionInboundUpdate(errorMessage: '豆包服务端错误：$msg'));
      return;
    }

    switch (frame.eventId) {
      case DoubaoBinaryProtocol.svrConnectionStarted:
        _sendStartSession();
      case DoubaoBinaryProtocol.svrConnectionFailed:
        _scheduleReconnect(
          '豆包建连失败：${frame.jsonPayload?['error'] ?? frame.jsonPayload}',
        );
      case DoubaoBinaryProtocol.svrSessionStarted:
        _sessionReady = true;
        _reconnectAttempts = 0;
        _emit(
          const SessionInboundUpdate(
            connectionState: CallConnectionState.connected,
            readyForMedia: true,
          ),
        );
      case DoubaoBinaryProtocol.svrSessionFailed:
        _emit(
          SessionInboundUpdate(
            connectionState: CallConnectionState.error,
            errorMessage:
                '豆包会话启动失败：${frame.jsonPayload?['error'] ?? frame.jsonPayload}',
          ),
        );
      case DoubaoBinaryProtocol.svrTtsResponse:
        final pcm = frame.audioBytes;
        if (pcm != null && pcm.isNotEmpty) {
          _emit(SessionInboundUpdate(aiPcmChunk: pcm));
        }
      case DoubaoBinaryProtocol.svrChatResponse:
        final text = frame.jsonPayload?['content'] as String? ?? '';
        if (text.isNotEmpty) {
          _emit(SessionInboundUpdate(aiTextDelta: text));
        }
      case DoubaoBinaryProtocol.svrTtsEnded:
      case DoubaoBinaryProtocol.svrChatEnded:
        _emit(const SessionInboundUpdate(aiTurnFinished: true));
      case DoubaoBinaryProtocol.svrAsrInfo:
        _emit(const SessionInboundUpdate(serverInterrupted: true));
      case DoubaoBinaryProtocol.svrAsrResponse:
        final results = frame.jsonPayload?['results'];
        if (results is List && results.isNotEmpty && results.first is Map) {
          final first = results.first as Map;
          final isInterim = first['is_interim'] as bool? ?? false;
          final text = (first['text'] as String? ?? '').trim();
          if (!isInterim && text.isNotEmpty) {
            _emit(SessionInboundUpdate(userTranscript: text));
          }
        }
      case DoubaoBinaryProtocol.svrUsageResponse:
        final json = frame.jsonPayload;
        if (json != null) {
          final metrics = _cacheOptimizer
              .strategyFor(AiProviderId.doubao)
              .parseUsageMetrics(json);
          if (metrics != null) {
            _emit(SessionInboundUpdate(usageMetrics: metrics));
          }
        }
      case DoubaoBinaryProtocol.svrDialogError:
        _emit(
          SessionInboundUpdate(
            errorMessage: '豆包对话错误：${frame.jsonPayload ?? "未知错误"}',
          ),
        );
      default:
        break;
    }
  }

  void _scheduleReconnect(String reason) {
    if (_manualDisconnect) return;
    _sessionReady = false;
    _reconnectAttempts += 1;
    if (_reconnectAttempts > 5) {
      _emit(
        SessionInboundUpdate(
          connectionState: CallConnectionState.error,
          errorMessage: '$reason（已达最大重连次数，请检查 App ID / Access Key / 资源权限）',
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

  @override
  Future<void> sendAudioUnit({
    required Uint8List pcm16Mono16k,
    bool forceListen = false,
    String? jpegFrameBase64,
  }) async {
    final sink = _channel?.sink;
    if (sink == null || !_sessionReady || pcm16Mono16k.isEmpty) return;

    sink.add(
      DoubaoBinaryProtocol.encodeAudioTask(
        sessionId: _sessionId,
        pcm16Mono16k: pcm16Mono16k,
      ),
    );
  }

  @override
  Future<void> sendTextMessage(String text) async {
    final trimmed = text.trim();
    final sink = _channel?.sink;
    if (trimmed.isEmpty || sink == null || !_sessionReady) return;

    sink.add(
      DoubaoBinaryProtocol.encodeJsonEvent(
        eventId: DoubaoBinaryProtocol.evtChatTextQuery,
        sessionId: _sessionId,
        payload: <String, Object?>{'content': trimmed},
      ),
    );
  }

  @override
  Future<void> sendToolResult({
    required String toolCallId,
    required String result,
  }) async {
    await sendTextMessage(result);
  }

  @override
  Future<void> triggerBargeIn() async {
    // Doubao V3 server VAD interrupts automatically on incoming speech frames.
  }

  @override
  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final sink = _channel?.sink;
    if (sink != null && _sessionReady) {
      try {
        sink.add(
          DoubaoBinaryProtocol.encodeJsonEvent(
            eventId: DoubaoBinaryProtocol.evtFinishSession,
            sessionId: _sessionId,
          ),
        );
        sink.add(
          DoubaoBinaryProtocol.encodeJsonEvent(
            eventId: DoubaoBinaryProtocol.evtFinishConnection,
          ),
        );
      } catch (_) {
        // Ignore teardown write failures.
      }
    }
    _sessionReady = false;
    await _socketSub?.cancel();
    _socketSub = null;
    await _channel?.sink.close();
    _channel = null;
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
