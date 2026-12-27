import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_nook/core/cache/prompt_cache_optimizer.dart';
import 'package:omni_nook/core/protocol/o5_events.dart';
import 'package:omni_nook/core/session/gemini_live_session_engine.dart';
import 'package:omni_nook/core/session/realtime_session_client.dart';
import 'package:omni_nook/domain/models/call_models.dart';
import 'package:omni_nook/domain/models/provider_models.dart';

void main() {
  group('GeminiLiveSessionEngine setup & frame parsing', () {
    test('normalizes model names and injects caching compression options', () {
      expect(
        GeminiLiveSessionEngine.normalizeModel('gemini-4-live'),
        'models/gemini-4-live',
      );
      expect(
        GeminiLiveSessionEngine.normalizeModel('models/gemini-live-1'),
        'models/gemini-live-1',
      );

      final config = ProviderProfileConfig.defaultsFor(AiProviderId.google)
          .copyWith(
            apiKey: 'test-key',
            realtimeModel: 'gemini-4-live',
            realtimeVoice: 'Aoede',
          );
      final frame = GeminiLiveSessionEngine.buildSetupFrame(
        config: config,
        prompt: const StructuredPromptPayload(
          staticPrefix: '静态陪伴规则',
          semiStaticContext: '最近笔记摘要',
        ),
        tools: const <O5ToolDefinition>[
          O5ToolDefinition(name: 'generate_daily_note', description: '生成今日笔记'),
        ],
        enablePromptCaching: true,
        cacheStrategy: const GoogleGeminiCacheStrategy(),
        resumptionHandle: 'handle-abc',
      );

      final setup = frame['setup'] as Map<String, Object?>;
      expect(setup['model'], 'models/gemini-4-live');
      expect(setup['contextWindowCompression'], isNotNull);
      expect(
        (setup['sessionResumption'] as Map<String, Object?>)['handle'],
        'handle-abc',
      );

      final genCfg = setup['generationConfig'] as Map<String, Object?>;
      final speech = genCfg['speechConfig'] as Map<String, Object?>;
      final voice =
          ((speech['voiceConfig']
                  as Map<String, Object?>)['prebuiltVoiceConfig']
              as Map<String, Object?>)['voiceName'];
      expect(voice, 'Aoede');

      final tools = setup['tools'] as List<Object?>;
      final decls =
          (tools.first as Map<String, Object?>)['functionDeclarations']
              as List<Object?>;
      expect((decls.first as Map<String, Object?>)['behavior'], 'NON_BLOCKING');
    });

    test(
      'parses setupComplete, PCM audio, transcriptions, interrupt, usage',
      () async {
        final engine = GeminiLiveSessionEngine();
        addTearDown(engine.dispose);

        final events = <SessionInboundUpdate>[];
        final sub = engine.updates.listen(events.add);
        addTearDown(sub.cancel);

        engine
          ..processServerFrameForTest(<String, Object?>{
            'setupComplete': <String, Object?>{'sessionId': 's-1'},
          })
          ..processServerFrameForTest(<String, Object?>{
            'serverContent': <String, Object?>{
              'inputTranscription': <String, Object?>{'text': '你好呀'},
              'modelTurn': <String, Object?>{
                'parts': <Map<String, Object?>>[
                  <String, Object?>{
                    'inlineData': <String, Object?>{
                      'mimeType': 'audio/pcm;rate=24000',
                      'data': base64Encode(
                        Uint8List.fromList(<int>[1, 0, 2, 0]),
                      ),
                    },
                  },
                ],
              },
              'outputTranscription': <String, Object?>{'text': '我在呢！'},
              'turnComplete': true,
            },
            'usageMetadata': <String, Object?>{
              'promptTokenCount': 1000,
              'cachedContentTokenCount': 750,
              'responseTokenCount': 120,
            },
          })
          ..processServerFrameForTest(<String, Object?>{
            'serverContent': <String, Object?>{'interrupted': true},
          });

        await Future<void>.delayed(const Duration(milliseconds: 10));

        expect(
          events.any(
            (SessionInboundUpdate e) =>
                e.connectionState == CallConnectionState.connected &&
                e.readyForMedia,
          ),
          isTrue,
        );
        expect(
          events.any((SessionInboundUpdate e) => e.userTranscript == '你好呀'),
          isTrue,
        );
        expect(
          events.any(
            (SessionInboundUpdate e) =>
                e.aiPcmChunk != null && e.aiPcmChunk!.length == 4,
          ),
          isTrue,
        );
        expect(
          events.any((SessionInboundUpdate e) => e.aiTextDelta == '我在呢！'),
          isTrue,
        );
        expect(
          events.any((SessionInboundUpdate e) => e.aiTurnFinished),
          isTrue,
        );
        expect(
          events.any((SessionInboundUpdate e) => e.serverInterrupted),
          isTrue,
        );

        final metricsEvent = events.firstWhere(
          (SessionInboundUpdate e) => e.usageMetrics != null,
        );
        expect(metricsEvent.usageMetrics!.cachedTokens, 750);
        expect(metricsEvent.usageMetrics!.hitRatePercent, '75%');
      },
    );
  });
}
