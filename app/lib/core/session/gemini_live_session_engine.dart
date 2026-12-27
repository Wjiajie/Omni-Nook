import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../domain/models/call_models.dart';
import '../../domain/models/provider_models.dart';
import '../cache/prompt_cache_optimizer.dart';
import '../protocol/o5_events.dart';
import 'realtime_session_client.dart';

/// Google Gemini Live API (`BidiGenerateContent` WebSocket) realtime engine.
///
/// Key optimizations built in:
/// - `x-goog-api-key` handshake auth (not Bearer);
/// - Handles both text and UTF-8 binary JSON frames (Gemini sends binary frames);
/// - Injects `contextWindowCompression` (`slidingWindow`) & `sessionResumption`
///   via [GoogleGeminiCacheStrategy] to avoid hard 2m/15m caps and keep context across reconnects;
/// - Reports `usageMetadata.cachedContentTokenCount` via [CacheUsageMetrics];
/// - Supports NON_BLOCKING function calls (`scheduling: WHEN_IDLE`) and `<150ms` barge-in suppression.
class GeminiLiveSessionEngine implements RealtimeSessionClient {
  GeminiLiveSessionEngine({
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

  final StreamController<SessionInboundUpdate> _updates =
      StreamController<SessionInboundUpdate>.broadcast();
  final Map<String, String> _toolCallNames = <String, String>{};

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _socketSub;
  Timer? _reconnectTimer;

  ProviderProfileConfig? _lastConfig;
  StructuredPromptPayload? _lastPrompt;
  List<O5ToolDefinition> _lastTools = const <O5ToolDefinition>[];
  bool _enablePromptCaching = true;

  bool _manualDisconnect = false;
  bool _setupComplete = false;
  bool _turnOpen = false;
  bool _suppressing = false;
  String? _resumptionHandle;
  int _reconnectAttempts = 0;

  @override
  AiProviderId get providerId => AiProviderId.google;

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

  /// Normalizes `gemini-4-live` -> `models/gemini-4-live`.
  static String normalizeModel(String rawModel) {
    final trimmed = rawModel.trim();
    if (trimmed.isEmpty) {
      return AiProviderRegistry.google.defaultRealtimeModel;
    }
    return trimmed.contains('/') ? trimmed : 'models/$trimmed';
  }

  static Map<String, Object?> buildSetupFrame({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required List<O5ToolDefinition> tools,
    required bool enablePromptCaching,
    required ProviderCacheStrategy cacheStrategy,
    String? resumptionHandle,
  }) {
    final instructions = prompt.toCombinedSystemInstructions();
    final voice = config.realtimeVoice.trim().isNotEmpty
        ? config.realtimeVoice.trim()
        : AiProviderRegistry.google.defaultRealtimeVoice;
    final cacheOptions = cacheStrategy.buildRealtimeCacheOptions(
      enabled: enablePromptCaching,
      resumptionHandle: resumptionHandle,
    );

    final functionDeclarations = tools
        .map(
          (O5ToolDefinition tool) => <String, Object?>{
            'name': tool.name,
            if (tool.description != null) 'description': tool.description,
            'parametersJsonSchema':
                tool.parameters ?? <String, Object?>{'type': 'object'},
            'behavior': 'NON_BLOCKING',
          },
        )
        .toList();

    return <String, Object?>{
      'setup': <String, Object?>{
        'model': normalizeModel(config.realtimeModel),
        'generationConfig': <String, Object?>{
          'responseModalities': <String>['AUDIO'],
          'speechConfig': <String, Object?>{
            'voiceConfig': <String, Object?>{
              'prebuiltVoiceConfig': <String, Object?>{'voiceName': voice},
            },
          },
        },
        if (instructions.isNotEmpty)
          'systemInstruction': <String, Object?>{
            'parts': <Map<String, String>>[
              <String, String>{'text': instructions},
            ],
          },
        if (functionDeclarations.isNotEmpty)
          'tools': <Map<String, Object?>>[
            <String, Object?>{'functionDeclarations': functionDeclarations},
          ],
        'outputAudioTranscription': <String, Object?>{},
        'inputAudioTranscription': <String, Object?>{},
        ...cacheOptions,
      },
    };
  }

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
    _enablePromptCaching = enablePromptCaching;
    _reconnectAttempts = 0;
    _resumptionHandle = null;
    await _openSocket();
  }

  Future<void> _openSocket() async {
    final config = _lastConfig;
    final prompt = _lastPrompt;
    if (config == null || prompt == null) return;

    _setupComplete = false;
    _turnOpen = false;
    _suppressing = false;

    _emit(
      SessionInboundUpdate(
        connectionState: _reconnectAttempts == 0
            ? CallConnectionState.connecting
            : CallConnectionState.reconnecting,
        statusBanner: _reconnectAttempts == 0
            ? '正在连接 Google Gemini Live…'
            : '连接波动，正在尝试续传重连（第 $_reconnectAttempts 次）…',
      ),
    );

    try {
      final rawUrl = config.realtimeUrl.trim().isNotEmpty
          ? config.realtimeUrl.trim()
          : AiProviderRegistry.google.defaultRealtimeUrl;
      final uri = Uri.parse(rawUrl);
      final headers = <String, dynamic>{'x-goog-api-key': config.apiKey.trim()};

      final channel = _channelFactory(uri, headers);
      _channel = channel;
      await channel.ready;

      final setupFrame = buildSetupFrame(
        config: config,
        prompt: prompt,
        tools: _lastTools,
        enablePromptCaching: _enablePromptCaching,
        cacheStrategy: _cacheOptimizer.strategyFor(AiProviderId.google),
        resumptionHandle: _resumptionHandle,
      );
      channel.sink.add(jsonEncode(setupFrame));

      await _socketSub?.cancel();
      _socketSub = channel.stream.listen(
        _handleIncoming,
        onError: (Object error, StackTrace _) {
          _scheduleReconnect('Gemini Live 连接错误：$error');
        },
        onDone: () {
          if (!_manualDisconnect) {
            final code = channel.closeCode;
            final reason = channel.closeReason ?? '';
            final detail = code != null
                ? '连接关闭 (code=$code${reason.isNotEmpty ? ", $reason" : ""})'
                : '连接已断开';
            _scheduleReconnect(detail);
          }
        },
      );
    } catch (e) {
      _scheduleReconnect('Gemini Live 握手失败：$e');
    }
  }

  void _handleIncoming(dynamic message) {
    final String textPayload;
    if (message is String) {
      textPayload = message;
    } else if (message is List<int>) {
      textPayload = utf8.decode(message, allowMalformed: true);
    } else {
      return;
    }

    try {
      final decoded = jsonDecode(textPayload);
      if (decoded is! Map) return;
      final frame = Map<String, Object?>.from(decoded);
      _processServerFrame(frame);
    } catch (e) {
      _emit(SessionInboundUpdate(errorMessage: 'Gemini 协议解析异常：$e'));
    }
  }

  @visibleForTesting
  void processServerFrameForTest(Map<String, Object?> frame) {
    _processServerFrame(frame);
  }

  void _processServerFrame(Map<String, Object?> frame) {
    if (frame.containsKey('setupComplete')) {
      _setupComplete = true;
      _reconnectAttempts = 0;
      _emit(
        const SessionInboundUpdate(
          connectionState: CallConnectionState.connected,
          readyForMedia: true,
        ),
      );
      return;
    }

    if (frame.containsKey('error')) {
      final err = frame['error'];
      final message = err is Map
          ? (err['message'] as String? ?? err.toString())
          : err.toString();
      _emit(SessionInboundUpdate(errorMessage: 'Gemini 服务端错误：$message'));
      return;
    }

    final resumptionUpdate = frame['sessionResumptionUpdate'];
    if (resumptionUpdate is Map) {
      final newHandle = resumptionUpdate['newHandle'] as String?;
      final resumable = resumptionUpdate['resumable'] as bool? ?? true;
      if (resumable && newHandle != null && newHandle.isNotEmpty) {
        _resumptionHandle = newHandle;
      }
    }

    final metrics = _cacheOptimizer
        .strategyFor(AiProviderId.google)
        .parseUsageMetrics(frame);
    if (metrics != null) {
      _emit(SessionInboundUpdate(usageMetrics: metrics));
    }

    if (frame.containsKey('goAway')) {
      _scheduleReconnect('服务端会话即将切换，正在无缝续传…');
      return;
    }

    final toolCall = frame['toolCall'];
    if (toolCall is Map && toolCall['functionCalls'] is List) {
      for (final rawCall in toolCall['functionCalls'] as List<dynamic>) {
        if (rawCall is! Map) continue;
        final id = rawCall['id'] as String? ?? '';
        final name = rawCall['name'] as String? ?? '';
        if (id.isEmpty || name.isEmpty) continue;
        _toolCallNames[id] = name;
        _emit(
          SessionInboundUpdate(
            toolCall: O5ToolCallDoneEvent(
              toolCallId: id,
              name: name,
              argsRaw: jsonEncode(rawCall['args'] ?? const <String, Object?>{}),
            ),
          ),
        );
      }
    }

    final serverContent = frame['serverContent'];
    if (serverContent is Map) {
      _handleServerContent(Map<String, Object?>.from(serverContent));
    }
  }

  void _handleServerContent(Map<String, Object?> content) {
    if (content['interrupted'] == true) {
      _turnOpen = false;
      _suppressing = false;
      _emit(const SessionInboundUpdate(serverInterrupted: true));
      return;
    }

    final inputTranscription = content['inputTranscription'];
    if (inputTranscription is Map) {
      final userText = (inputTranscription['text'] as String? ?? '').trim();
      if (userText.isNotEmpty) {
        _emit(SessionInboundUpdate(userTranscript: userText));
      }
    }

    if (!_suppressing) {
      final modelTurn = content['modelTurn'];
      if (modelTurn is Map && modelTurn['parts'] is List) {
        for (final rawPart in modelTurn['parts'] as List<dynamic>) {
          if (rawPart is! Map) continue;
          final inlineData = rawPart['inlineData'];
          if (inlineData is! Map) continue;
          final b64 = inlineData['data'] as String? ?? '';
          if (b64.isEmpty) continue;
          var pcm = base64Decode(b64);
          if (pcm.length.isOdd) {
            pcm = Uint8List.sublistView(pcm, 0, pcm.length - 1);
          }
          if (pcm.isEmpty) continue;
          _turnOpen = true;
          _emit(SessionInboundUpdate(aiPcmChunk: pcm));
        }
      }

      final outputTranscription = content['outputTranscription'];
      if (outputTranscription is Map) {
        final spoken = outputTranscription['text'] as String? ?? '';
        if (spoken.isNotEmpty) {
          _turnOpen = true;
          _emit(SessionInboundUpdate(aiTextDelta: spoken));
        }
      }
    }

    if (content['turnComplete'] == true) {
      final wasOpen = _turnOpen;
      _turnOpen = false;
      _suppressing = false;
      if (wasOpen) {
        _emit(const SessionInboundUpdate(aiTurnFinished: true));
      }
    }
  }

  void _scheduleReconnect(String reason) {
    if (_manualDisconnect) return;
    _setupComplete = false;
    _reconnectAttempts += 1;
    if (_reconnectAttempts > 5) {
      _emit(
        SessionInboundUpdate(
          connectionState: CallConnectionState.error,
          errorMessage: '$reason（已达最大重连次数，请检查 API Key、模型名或代理网络）',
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
    if (sink == null || !_setupComplete) return;

    if (forceListen) {
      await triggerBargeIn();
    }

    if (pcm16Mono16k.isNotEmpty) {
      sink.add(
        jsonEncode(<String, Object?>{
          'realtimeInput': <String, Object?>{
            'audio': <String, Object?>{
              'data': base64Encode(pcm16Mono16k),
              'mimeType': 'audio/pcm;rate=16000',
            },
          },
        }),
      );
    }

    if (jpegFrameBase64 != null && jpegFrameBase64.isNotEmpty) {
      sink.add(
        jsonEncode(<String, Object?>{
          'realtimeInput': <String, Object?>{
            'video': <String, Object?>{
              'data': jpegFrameBase64,
              'mimeType': 'image/jpeg',
            },
          },
        }),
      );
    }
  }

  @override
  Future<void> sendTextMessage(String text) async {
    final trimmed = text.trim();
    final sink = _channel?.sink;
    if (trimmed.isEmpty || sink == null || !_setupComplete) return;

    sink.add(
      jsonEncode(<String, Object?>{
        'realtimeInput': <String, Object?>{'text': trimmed},
      }),
    );
  }

  @override
  Future<void> sendToolResult({
    required String toolCallId,
    required String result,
  }) async {
    final sink = _channel?.sink;
    if (sink == null || !_setupComplete) return;
    final name = _toolCallNames[toolCallId] ?? 'generate_daily_note';
    sink.add(
      jsonEncode(<String, Object?>{
        'toolResponse': <String, Object?>{
          'functionResponses': <Map<String, Object?>>[
            <String, Object?>{
              'id': toolCallId,
              'name': name,
              'response': <String, Object?>{'result': result},
              'scheduling': 'WHEN_IDLE',
            },
          ],
        },
      }),
    );
  }

  @override
  Future<void> triggerBargeIn() async {
    // Gemini Live uses server-side automatic VAD interruption; locally drop
    // remaining buffered turn frames until turnComplete/interrupted arrives.
    if (_turnOpen) {
      _suppressing = true;
    }
  }

  @override
  Future<void> disconnect() async {
    _manualDisconnect = true;
    _setupComplete = false;
    _turnOpen = false;
    _suppressing = false;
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
