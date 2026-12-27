import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_nook/core/cache/prompt_cache_optimizer.dart';
import 'package:omni_nook/core/protocol/o5_events.dart';
import 'package:omni_nook/core/protocol/o5_pcm_codec.dart';
import 'package:omni_nook/core/session/realtime_session_client.dart';
import 'package:omni_nook/core/session/semantic_v5_session_engine.dart';
import 'package:omni_nook/domain/models/call_models.dart';
import 'package:omni_nook/domain/models/provider_models.dart';
import 'package:omni_nook/storage/secure_config_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _FakeSink implements WebSocketSink {
  _FakeSink(this._controller, this.sentMessages);

  final StreamController<dynamic> _controller;
  final List<String> sentMessages;
  bool closed = false;

  @override
  void add(dynamic data) {
    sentMessages.add(data.toString());
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    _controller.addError(error, stackTrace);
  }

  @override
  Future<dynamic> addStream(Stream<dynamic> stream) =>
      _controller.addStream(stream);

  @override
  Future<dynamic> close([int? closeCode, String? closeReason]) async {
    closed = true;
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }

  @override
  Future<dynamic> get done => _controller.done;
}

class _FakeWebSocketChannel extends Fake implements WebSocketChannel {
  _FakeWebSocketChannel() {
    _sink = _FakeSink(_incoming, sentMessages);
  }

  final StreamController<dynamic> _incoming = StreamController<dynamic>();
  final List<String> sentMessages = <String>[];
  late final _FakeSink _sink;
  int? fakeCloseCode;
  String? fakeCloseReason;

  void pushServerJson(Map<String, Object?> json) {
    _incoming.add(jsonEncode(json));
  }

  @override
  int? get closeCode => fakeCloseCode;

  @override
  String? get closeReason => fakeCloseReason;

  @override
  String? get protocol => null;

  @override
  Future<void> get ready => Future<void>.value();

  @override
  WebSocketSink get sink => _sink;

  @override
  Stream<dynamic> get stream => _incoming.stream;
}

void main() {
  group('O5PcmCodec', () {
    test('normalizes PCM16 to exact 1.0s (32,000 bytes @ 16kHz)', () {
      final empty = O5PcmCodec.normalizeOneSecondPcm16(Uint8List(0));
      expect(empty.length, 32000);
      expect(empty.every((int b) => b == 0), isTrue);

      final short = Uint8List.fromList(<int>[1, 2, 3, 4]);
      final padded = O5PcmCodec.normalizeOneSecondPcm16(short);
      expect(padded.length, 32000);
      expect(padded.sublist(0, 4), <int>[1, 2, 3, 4]);
      expect(padded[4], 0);

      final oversized = Uint8List(40000)..fillRange(0, 40000, 7);
      final sliced = O5PcmCodec.normalizeOneSecondPcm16(oversized);
      expect(sliced.length, 32000);
      expect(sliced.last, 7);
    });

    test('converts s16le <-> float32 LE with clamping and NaN safety', () {
      final pcm = Uint8List(6);
      ByteData.sublistView(pcm)
        ..setInt16(0, 0, Endian.little)
        ..setInt16(2, 16384, Endian.little)
        ..setInt16(4, -32768, Endian.little);
      final f32 = O5PcmCodec.pcm16ToFloat32Le(pcm);
      final fView = ByteData.sublistView(f32);
      expect(fView.getFloat32(0, Endian.little), closeTo(0.0, 1e-6));
      expect(fView.getFloat32(4, Endian.little), closeTo(0.5, 1e-6));
      expect(fView.getFloat32(8, Endian.little), closeTo(-1.0, 1e-6));

      final dirtyF32 = Uint8List(16);
      ByteData.sublistView(dirtyF32)
        ..setFloat32(0, double.nan, Endian.little)
        ..setFloat32(4, 1.5, Endian.little)
        ..setFloat32(8, -2.0, Endian.little)
        ..setFloat32(12, 0.25, Endian.little);
      final back = O5PcmCodec.float32LeToPcm16(dirtyF32);
      final bView = ByteData.sublistView(back);
      expect(bView.getInt16(0, Endian.little), 0);
      expect(bView.getInt16(2, Endian.little), 32767);
      expect(bView.getInt16(4, Endian.little), -32768);
      expect(bView.getInt16(6, Endian.little), 8192);
    });
  });

  group('SemanticV5SessionEngine', () {
    test('builds canonical audio/omni URI with ref_audio_lang', () {
      final cfg = ProviderProfileConfig.defaultsFor(AiProviderId.minicpm)
          .copyWith(apiKey: 'mb-key');
      final audioUri = SemanticV5SessionEngine.buildEffectiveUri(
        cfg,
        visionEnabled: false,
      );
      expect(audioUri.queryParameters['model'], 'MiniCPM-o-5.5');
      expect(audioUri.queryParameters['mode'], 'audio');
      expect(audioUri.queryParameters['ref_audio_lang'], 'zh');

      final omniUri = SemanticV5SessionEngine.buildEffectiveUri(
        cfg,
        visionEnabled: true,
      );
      expect(omniUri.queryParameters['mode'], 'omni');
    });

    test('rewrites legacy platform.modelbest.cn?duplex=1 URI and marks HTTP 200/404 fatal', () async {
      final legacy = ProviderProfileConfig.defaultsFor(AiProviderId.minicpm)
          .copyWith(
            apiKey: 'mb-key',
            realtimeUrl: 'wss://platform.modelbest.cn/v1/realtime?duplex=1',
          );
      final fixed = SemanticV5SessionEngine.buildEffectiveUri(
        legacy,
        visionEnabled: false,
      );
      expect(fixed.host, 'api.modelbest.cn');
      expect(fixed.path, '/v1/realtime');
      expect(fixed.queryParameters.containsKey('duplex'), isFalse);
      expect(fixed.queryParameters['mode'], 'audio');
      expect(fixed.queryParameters['model'], 'MiniCPM-o-5.5');
      expect(fixed.queryParameters['ref_audio_lang'], 'zh');

      expect(
        SemanticV5SessionEngine.isFatalError(
          message: 'WebSocketException: Connection was not upgraded to websocket, HTTP status code: 200',
        ),
        isTrue,
      );
      expect(
        SemanticV5SessionEngine.isFatalError(message: 'HTTP status code: 404'),
        isTrue,
      );

      SharedPreferences.setMockInitialValues(<String, Object>{
        'pref_minicpm_realtime_url':
            'wss://platform.modelbest.cn/v1/realtime?duplex=1',
        'pref_provider_minicpm_rt_url':
            'wss://platform.modelbest.cn/v1/realtime?duplex=1',
        'pref_provider_minicpm_llm_model': 'minicpm-o-5.5',
      });
      final store = SecureConfigStore(secretVault: InMemorySecretVault());
      final loaded = await store.load();
      final minicpm = loaded.profileOf(AiProviderId.minicpm);
      expect(
        minicpm.realtimeUrl,
        'wss://api.modelbest.cn/v1/realtime?model=MiniCPM-o-5.5&mode=audio',
      );
      expect(minicpm.llmModel, 'MiniCPM5-15B-A2.5B');
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('pref_provider_minicpm_llm_model'),
        'MiniCPM5-15B-A2.5B',
      );
      expect(
        prefs.getString('pref_provider_minicpm_rt_url'),
        'wss://api.modelbest.cn/v1/realtime?model=MiniCPM-o-5.5&mode=audio',
      );
      expect(prefs.getString('pref_minicpm_realtime_url'), isNull);
    });

    test('gates media until session.created, encodes float32 LE, enforces ACK, and decodes 24kHz audio', () async {
      final createdSockets = <_FakeWebSocketChannel>[];
      final seenHeaders = <Map<String, dynamic>>[];
      final seenUris = <Uri>[];

      final engine = SemanticV5SessionEngine(
        channelFactory: (Uri uri, Map<String, dynamic> headers) {
          seenUris.add(uri);
          seenHeaders.add(headers);
          final fake = _FakeWebSocketChannel();
          createdSockets.add(fake);
          return fake;
        },
      );
      final updates = <SessionInboundUpdate>[];
      final sub = engine.updates.listen(updates.add);

      final cfg = ProviderProfileConfig.defaultsFor(AiProviderId.minicpm)
          .copyWith(apiKey: 'mb-secret-key');
      await engine.connect(
        config: cfg,
        prompt: const StructuredPromptPayload(staticPrefix: '你是陪伴伙伴'),
        tools: const <O5ToolDefinition>[],
      );

      expect(engine.preferredOutputSampleRate, 24000);
      expect(seenUris.single.queryParameters['mode'], 'audio');
      expect(seenHeaders.single, <String, dynamic>{
        'Authorization': 'Bearer mb-secret-key',
      });
      expect(seenHeaders.single.containsKey('X-Protocol-Version'), isFalse);

      final ws = createdSockets.single;
      final initFrame =
          jsonDecode(ws.sentMessages.single) as Map<String, Object?>;
      expect(initFrame['type'], 'session.init');
      expect(
        (initFrame['payload']! as Map<String, Object?>)['input_mode'],
        'audio',
      );
      expect(updates.any((SessionInboundUpdate u) => u.readyForMedia), isFalse);

      // Queue two units before session.created -> neither should be transmitted yet.
      await engine.sendAudioUnit(pcm16Mono16k: Uint8List(320));
      await engine.sendAudioUnit(pcm16Mono16k: Uint8List(320));
      expect(ws.sentMessages.length, 1);

      // Server signals session.created -> readyForMedia fires and ONLY unit_001 is sent.
      ws.pushServerJson(<String, Object?>{
        'type': 'session.created',
        'session_id': 's-1',
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(updates.any((SessionInboundUpdate u) => u.readyForMedia), isTrue);
      expect(ws.sentMessages.length, 2);

      final firstUnit = jsonDecode(ws.sentMessages[1]) as Map<String, Object?>;
      expect(firstUnit.containsKey('input_id'), isFalse);
      final input = firstUnit['input']! as Map<String, Object?>;
      expect(input['input_id'], 'unit_001');
      expect(input.containsKey('video_frames'), isFalse);
      final uploadedRaw = base64Decode(input['audio_base64']! as String);
      expect(uploadedRaw.length, 64000); // 16k * 1s * float32(4B)

      // Server emits unit.started(with input_id) then unit.committed(without input_id) -> releases unit_002!
      ws.pushServerJson(<String, Object?>{
        'type': 'response.unit.started',
        'unit_index': 0,
        'input_id': 'unit_001',
      });
      ws.pushServerJson(<String, Object?>{
        'type': 'response.unit.committed',
        'unit_index': 0,
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ws.sentMessages.length, 3);
      final secondInput =
          (jsonDecode(ws.sentMessages[2]) as Map<String, Object?>)['input']!
              as Map<String, Object?>;
      expect(secondInput['input_id'], 'unit_002');

      // Downlink float32 LE audio + steps text -> decoded to PCM16 s16le.
      final outFloat = Uint8List(8);
      ByteData.sublistView(outFloat)
        ..setFloat32(0, 0.5, Endian.little)
        ..setFloat32(4, -0.5, Endian.little);
      ws.pushServerJson(<String, Object?>{
        'type': 'response.spoken.delta',
        'steps': <Map<String, Object?>>[
          <String, Object?>{'kind': 'text', 'text': '你好呀'},
        ],
        'audio': base64Encode(outFloat),
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final spokenUpdate = updates.lastWhere(
        (SessionInboundUpdate u) => u.aiTextDelta == '你好呀',
      );
      expect(spokenUpdate.aiPcmChunk, isNotNull);
      expect(spokenUpdate.aiPcmChunk!.length, 4);
      final pcmView = ByteData.sublistView(spokenUpdate.aiPcmChunk!);
      expect(pcmView.getInt16(0, Endian.little), 16384);
      expect(pcmView.getInt16(2, Endian.little), -16384);

      // Switching to vision mode reconnects cleanly with mode=omni & sends 1 JPEG frame.
      await engine.setVisionMode(true);
      expect(createdSockets.length, 2);
      expect(seenUris.last.queryParameters['mode'], 'omni');
      final ws2 = createdSockets.last;
      ws2.pushServerJson(<String, Object?>{
        'type': 'session.created',
        'session_id': 's-2',
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await engine.sendAudioUnit(pcm16Mono16k: Uint8List(0));
      final omniUnit =
          (jsonDecode(ws2.sentMessages.last) as Map<String, Object?>)['input']!
              as Map<String, Object?>;
      final frames = omniUnit['video_frames']! as List<Object?>;
      expect(frames.length, 1);

      await sub.cancel();
      await engine.dispose();
    });

    test(
      'short-circuits immediately on fatal invalid_api_key without retrying',
      () async {
        var connectCount = 0;
        late _FakeWebSocketChannel socket;
        final engine = SemanticV5SessionEngine(
          channelFactory: (Uri uri, Map<String, dynamic> headers) {
            connectCount += 1;
            socket = _FakeWebSocketChannel();
            return socket;
          },
        );
        final updates = <SessionInboundUpdate>[];
        final sub = engine.updates.listen(updates.add);

        await engine.connect(
          config: ProviderProfileConfig.defaultsFor(AiProviderId.minicpm)
              .copyWith(apiKey: 'bad-key'),
          prompt: const StructuredPromptPayload(staticPrefix: 'sys'),
          tools: const <O5ToolDefinition>[],
        );

        socket.pushServerJson(<String, Object?>{
          'type': 'error',
          'error': <String, Object?>{
            'code': 'invalid_api_key',
            'message': 'API 密钥无效或已停用',
          },
        });
        await Future<void>.delayed(const Duration(milliseconds: 40));

        expect(connectCount, 1);
        final errorUpdate = updates.last;
        expect(errorUpdate.connectionState, CallConnectionState.error);
        expect(errorUpdate.errorMessage, contains('invalid_api_key'));
        expect(
          updates.any(
            (SessionInboundUpdate u) =>
                u.connectionState == CallConnectionState.reconnecting,
          ),
          isFalse,
        );

        await sub.cancel();
        await engine.dispose();
      },
    );

    test('triggers reconnect if session.created is not received before initTimeout', () async {
      final engine = SemanticV5SessionEngine(
        initTimeout: const Duration(milliseconds: 60),
        channelFactory: (Uri uri, Map<String, dynamic> headers) {
          return _FakeWebSocketChannel();
        },
      );
      expect(engine.requiresContinuousAudioClock, isTrue);

      final updates = <SessionInboundUpdate>[];
      final sub = engine.updates.listen(updates.add);

      await engine.connect(
        config: ProviderProfileConfig.defaultsFor(AiProviderId.minicpm)
            .copyWith(apiKey: 'test-key'),
        prompt: const StructuredPromptPayload(staticPrefix: 'sys'),
        tools: const <O5ToolDefinition>[],
      );

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(
        updates.any(
          (SessionInboundUpdate u) =>
              u.connectionState == CallConnectionState.reconnecting &&
              (u.statusBanner ?? '').contains('初始化超时'),
        ),
        isTrue,
      );

      await sub.cancel();
      await engine.dispose();
    });

    test('attaches bundled preset WAV as tts_prompt_audio and auto-downgrades if rejected', () async {
      final uris = <Uri>[];
      final sockets = <_FakeWebSocketChannel>[];
      final fakeWav = Uint8List.fromList(<int>[82, 73, 70, 70, 1, 2, 3, 4]);
      final engine = SemanticV5SessionEngine(
        voiceAssetLoader: (String path) async =>
            path.endsWith('en-male.wav') ? fakeWav : null,
        channelFactory: (Uri uri, Map<String, dynamic> headers) {
          uris.add(uri);
          final ws = _FakeWebSocketChannel();
          sockets.add(ws);
          return ws;
        },
      );
      final updates = <SessionInboundUpdate>[];
      final sub = engine.updates.listen(updates.add);

      await engine.connect(
        config: ProviderProfileConfig.defaultsFor(AiProviderId.minicpm)
            .copyWith(apiKey: 'test-key', realtimeVoice: 'en-male'),
        prompt: const StructuredPromptPayload(staticPrefix: 'sys'),
        tools: const <O5ToolDefinition>[],
      );

      expect(uris.first.queryParameters['ref_audio_lang'], 'en');
      final firstInit =
          jsonDecode(sockets.first.sentMessages.first) as Map<String, Object?>;
      final firstPayload = firstInit['payload']! as Map<String, Object?>;
      final ttsRef = firstPayload['tts_prompt_audio']! as Map<String, Object?>;
      expect(ttsRef['source'], 'base64');
      expect(ttsRef['format'], 'wav');
      expect(ttsRef['data'], base64Encode(fakeWav));

      // Simulate server rejecting tts_prompt_audio -> auto-downgrades & reconnects without it!
      sockets.first.pushServerJson(<String, Object?>{
        'type': 'error',
        'error': <String, Object?>{
          'code': 'invalid_request_error',
          'message': 'tts_prompt_audio is not supported on this endpoint',
        },
      });
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(sockets.length, 2);
      final secondInit =
          jsonDecode(sockets.last.sentMessages.first) as Map<String, Object?>;
      final secondPayload = secondInit['payload']! as Map<String, Object?>;
      expect(secondPayload.containsKey('tts_prompt_audio'), isFalse);

      // Default zh voice omits tts_prompt_audio from the start.
      final defaultSockets = <_FakeWebSocketChannel>[];
      final defaultEngine = SemanticV5SessionEngine(
        voiceAssetLoader: (_) async => fakeWav,
        channelFactory: (Uri uri, Map<String, dynamic> headers) {
          final ws = _FakeWebSocketChannel();
          defaultSockets.add(ws);
          return ws;
        },
      );
      await defaultEngine.connect(
        config: ProviderProfileConfig.defaultsFor(AiProviderId.minicpm)
            .copyWith(apiKey: 'test-key', realtimeVoice: 'zh'),
        prompt: const StructuredPromptPayload(staticPrefix: 'sys'),
        tools: const <O5ToolDefinition>[],
      );
      final defaultPayload =
          (jsonDecode(defaultSockets.first.sentMessages.first)
                  as Map<String, Object?>)['payload']!
              as Map<String, Object?>;
      expect(defaultPayload.containsKey('tts_prompt_audio'), isFalse);

      await sub.cancel();
      await defaultEngine.dispose();
      await engine.dispose();
    });
  });
}
