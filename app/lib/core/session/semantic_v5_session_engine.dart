import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../domain/models/call_models.dart';
import '../../domain/models/provider_models.dart';
import '../cache/prompt_cache_optimizer.dart';
import '../protocol/o5_events.dart';
import 'realtime_session_client.dart';

/// Full-duplex client targeting MiniCPM-o 5.5 (`semantic-v5` WebSocket).
class SemanticV5SessionEngine implements RealtimeSessionClient {
  SemanticV5SessionEngine({
    WebSocketChannel Function(Uri uri, Map<String, dynamic> headers)?
    channelFactory,
  }) : _channelFactory = channelFactory ?? _defaultChannelFactory;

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

  final StreamController<SessionInboundUpdate> _updates =
      StreamController<SessionInboundUpdate>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _socketSub;
  Timer? _reconnectTimer;

  ProviderProfileConfig? _lastConfig;
  List<O5SystemSegment> _lastSegments = const <O5SystemSegment>[];
  List<O5ToolDefinition> _lastTools = const <O5ToolDefinition>[];
  bool _manualDisconnect = false;
  bool _pendingForceListen = false;
  int _unitSeq = 0;
  int _reconnectAttempts = 0;

  @override
  AiProviderId get providerId => AiProviderId.minicpm;

  @override
  int get preferredInputSampleRate => 16000;

  @override
  int get preferredOutputSampleRate => 16000;

  @override
  int get audioUnitChunkBytes => 32000; // 1.0s @ 16kHz PCM16 mono (semantic-v5 unit)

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
    // Preserve static prefix as first segment for server-side prefix caching.
    _lastSegments = <O5SystemSegment>[
      O5SystemTextSegment(prompt.staticPrefix.trim()),
      if (prompt.semiStaticContext.trim().isNotEmpty)
        O5SystemTextSegment(prompt.semiStaticContext.trim()),
      if (prompt.dynamicSuffix.trim().isNotEmpty)
        O5SystemTextSegment(prompt.dynamicSuffix.trim()),
    ];
    _lastTools = tools;
    _reconnectAttempts = 0;
    await _openSocket();
  }

  Future<void> _openSocket() async {
    final config = _lastConfig;
    if (config == null) return;

    _emit(
      SessionInboundUpdate(
        connectionState: _reconnectAttempts == 0
            ? CallConnectionState.connecting
            : CallConnectionState.reconnecting,
        statusBanner: _reconnectAttempts == 0
            ? '正在连接 MiniCPM-o 5.5 (semantic-v5)…'
            : '网络波动，正在自动重连（第 $_reconnectAttempts 次）…',
      ),
    );

    try {
      final rawUrl = config.realtimeUrl.trim().isNotEmpty
          ? config.realtimeUrl.trim()
          : AiProviderRegistry.minicpm.defaultRealtimeUrl;
      final uri = Uri.parse(rawUrl);
      final headers = <String, dynamic>{
        if (config.apiKey.trim().isNotEmpty)
          'Authorization': 'Bearer ${config.apiKey.trim()}',
        'X-Protocol-Version': 'semantic-v5',
      };
      final channel = _channelFactory(uri, headers);
      _channel = channel;
      await channel.ready;

      _reconnectAttempts = 0;
      _emit(
        const SessionInboundUpdate(
          connectionState: CallConnectionState.connected,
          readyForMedia: true,
        ),
      );

      final initEvent = O5SessionInitEvent(
        segments: _lastSegments,
        tools: _lastTools,
        ttsPromptAudio: config.referenceVoicePath.trim().isNotEmpty
            ? O5AudioPathRef(config.referenceVoicePath.trim())
            : null,
      );
      channel.sink.add(initEvent.encode());

      await _socketSub?.cancel();
      _socketSub = channel.stream.listen(
        _handleIncoming,
        onError: (Object error, StackTrace _) {
          _scheduleReconnect('连接中断：$error');
        },
        onDone: () {
          if (!_manualDisconnect) {
            _scheduleReconnect('全双工连接已断开，正在指数退避重连…');
          }
        },
      );
    } catch (e) {
      _scheduleReconnect('连接失败：$e');
    }
  }

  void _handleIncoming(dynamic message) {
    if (message is! String) return;
    try {
      final event = O5ServerEvent.parseRaw(message);
      switch (event) {
        case O5SessionReadyEvent():
          _emit(
            const SessionInboundUpdate(
              connectionState: CallConnectionState.connected,
              readyForMedia: true,
            ),
          );
        case O5ResponseSpokenDeltaEvent():
          Uint8List? pcmBytes;
          if (event.audioBase64 != null && event.audioBase64!.isNotEmpty) {
            pcmBytes = base64Decode(event.audioBase64!);
          }
          _emit(
            SessionInboundUpdate(aiTextDelta: event.text, aiPcmChunk: pcmBytes),
          );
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
          _emit(SessionInboundUpdate(errorMessage: event.message));
        case O5ToolCallBeginEvent():
        case O5ToolCallDeltaEvent():
        case O5UnknownServerEvent():
          break;
      }
    } catch (e) {
      _emit(SessionInboundUpdate(errorMessage: '协议帧解析异常：$e'));
    }
  }

  void _scheduleReconnect(String reason) {
    if (_manualDisconnect) return;
    _reconnectAttempts += 1;
    if (_reconnectAttempts > 5) {
      _emit(
        SessionInboundUpdate(
          connectionState: CallConnectionState.error,
          errorMessage: '$reason（已达最大重连次数，请检查网络或 API Key）',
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
    if (sink == null) return;
    _unitSeq += 1;
    final shouldForceListen = forceListen || _pendingForceListen;
    _pendingForceListen = false;
    final event = O5InputAppendEvent(
      inputId: 'unit-$_unitSeq',
      audioBase64: base64Encode(pcm16Mono16k),
      forceListen: shouldForceListen ? true : null,
      videoFrames: jpegFrameBase64 == null ? null : <String>[jpegFrameBase64],
    );
    sink.add(event.encode());
  }

  @override
  Future<void> sendTextMessage(String text) async {
    final trimmed = text.trim();
    final sink = _channel?.sink;
    if (trimmed.isEmpty || sink == null) return;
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
    if (sink == null) return;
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
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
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
