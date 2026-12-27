import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:omni_nook/core/bus/agent_bus.dart';
import 'package:omni_nook/core/cache/audio_traffic_optimizer.dart';
import 'package:omni_nook/core/cache/prompt_cache_optimizer.dart';
import 'package:omni_nook/core/llm/llm_provider_client.dart';
import 'package:omni_nook/core/notes/daily_note_generator.dart';
import 'package:omni_nook/domain/models/avatar_models.dart';
import 'package:omni_nook/domain/models/provider_models.dart';
import 'package:omni_nook/storage/app_database.dart';

void main() {
  group('PromptCacheOptimizer shared logic & provider strategies', () {
    test('produces deterministic fingerprints and manages TTL handles', () {
      final optimizer = PromptCacheOptimizer();
      final fp1 = optimizer.computeFingerprint('固定人设\n\n昨日流水');
      final fp2 = optimizer.computeFingerprint('固定人设\n\n昨日流水');
      final fp3 = optimizer.computeFingerprint('固定人设\n\n不同流水');

      expect(fp1, fp2);
      expect(fp1, isNot(fp3));

      optimizer.storeHandle(
        providerId: AiProviderId.google,
        model: 'gemini-helium',
        fingerprint: fp1,
        handleId: 'cachedContents/abc',
      );
      final hit = optimizer.lookupHandle(
        providerId: AiProviderId.google,
        model: 'gemini-helium',
        fingerprint: fp1,
      );
      expect(hit?.handleId, 'cachedContents/abc');

      optimizer.invalidateHandle(
        providerId: AiProviderId.google,
        model: 'gemini-helium',
        fingerprint: fp1,
      );
      expect(
        optimizer.lookupHandle(
          providerId: AiProviderId.google,
          model: 'gemini-helium',
          fingerprint: fp1,
        ),
        isNull,
      );
    });

    test(
      'Google LLM creates & reuses explicit cachedContents for long prefixes',
      () async {
        final requestedPaths = <String>[];
        final mockClient = MockClient((http.Request req) async {
          requestedPaths.add(req.url.path);
          if (req.url.path.endsWith('/cachedContents')) {
            return http.Response(
              jsonEncode(<String, Object?>{'name': 'cachedContents/g-001'}),
              200,
            );
          }
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, Object?>{
                'candidates': <Map<String, Object?>>[
                  <String, Object?>{
                    'content': <String, Object?>{
                      'parts': <Map<String, String>>[
                        <String, String>{'text': '# 测试标题\n\n测试正文'},
                      ],
                    },
                  },
                ],
                'usageMetadata': <String, Object?>{
                  'promptTokenCount': 2600,
                  'cachedContentTokenCount': 2400,
                  'candidatesTokenCount': 80,
                },
              }),
            ),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        });

        final optimizer = PromptCacheOptimizer();
        final client = LlmProviderClient(
          httpClient: mockClient,
          cacheOptimizer: optimizer,
        );
        final config = ProviderProfileConfig.defaultsFor(AiProviderId.google)
            .copyWith(apiKey: 'g-key');

        final longContext = List<String>.filled(160, '今天聊了产品设计和架构优化。').join();
        final prompt = StructuredPromptPayload(
          staticPrefix: '你是笔记整理助手。',
          semiStaticContext: longContext,
          dynamicSuffix: '文风：温暖来信',
        );

        final first = await client.generate(config: config, prompt: prompt);
        expect(first.cacheMetrics?.cachedTokens, 2400);
        expect(first.cacheMetrics?.explicitCacheReused, isFalse);

        // Style rewrite keeps staticPrefix + semiStaticContext unchanged -> reuses handle!
        final second = await client.generate(
          config: config,
          prompt: StructuredPromptPayload(
            staticPrefix: prompt.staticPrefix,
            semiStaticContext: prompt.semiStaticContext,
            dynamicSuffix: '文风：极简子弹笔记',
          ),
        );
        expect(second.cacheMetrics?.explicitCacheReused, isTrue);
        expect(
          requestedPaths
              .where((String p) => p.endsWith('/cachedContents'))
              .length,
          1,
        );
      },
    );

    test('Doubao Ark uses Responses prefix caching and falls back to chat/completions', () async {
      final hits = <String>[];
      final mockClient = MockClient((http.Request req) async {
        hits.add(req.url.path);
        if (req.url.path.endsWith('/responses')) {
          return http.Response('{"error":"not_supported"}', 404);
        }
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'choices': <Map<String, Object?>>[
                <String, Object?>{
                  'message': <String, String>{'content': '# 降级成功\n\n豆包内容'},
                },
              ],
              'usage': <String, Object?>{
                'prompt_tokens': 1200,
                'prompt_tokens_details': <String, Object?>{
                  'cached_tokens': 900,
                },
                'completion_tokens': 60,
              },
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final client = LlmProviderClient(httpClient: mockClient);
      final config = ProviderProfileConfig.defaultsFor(AiProviderId.doubao)
          .copyWith(apiKey: 'ark-key');

      final res = await client.generate(
        config: config,
        prompt: const StructuredPromptPayload(
          staticPrefix: '系统规则',
          semiStaticContext: '对话流水',
          dynamicSuffix: '生成笔记',
        ),
      );

      expect(hits, <String>['/api/v3/responses', '/api/v3/chat/completions']);
      expect(res.text, contains('降级成功'));
      expect(res.cacheMetrics?.hitRatePercent, '75%');
    });

    test('DeepSeek uses disk cache metrics, disables thinking on flash, and ignores reasoning_content on pro', () async {
      final bodies = <Map<String, Object?>>[];
      final mockClient = MockClient((http.Request req) async {
        expect(req.url.toString(), 'https://api.deepseek.com/chat/completions');
        bodies.add(jsonDecode(req.body) as Map<String, Object?>);
        final model = (bodies.last['model'] as String?) ?? '';
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'choices': <Map<String, Object?>>[
                <String, Object?>{
                  'message': <String, Object?>{
                    'content': '# DeepSeek 日记\n\n干净正文',
                    if (model == 'deepseek-v4-pro')
                      'reasoning_content': '这段内部思考不应出现在笔记正文里',
                  },
                },
              ],
              'usage': <String, Object?>{
                'prompt_cache_hit_tokens': 800,
                'prompt_cache_miss_tokens': 200,
                'completion_tokens': 45,
              },
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final client = LlmProviderClient(httpClient: mockClient);
      final flashCfg = ProviderProfileConfig.defaultsFor(AiProviderId.deepseek)
          .copyWith(apiKey: 'ds-key');
      final flashRes = await client.generate(
        config: flashCfg,
        prompt: const StructuredPromptPayload(
          staticPrefix: '固定系统规则',
          semiStaticContext: '今天对话内容',
          dynamicSuffix: '整理成笔记',
        ),
      );

      expect(bodies[0]['model'], 'deepseek-flash');
      expect(bodies[0]['thinking'], <String, String>{'type': 'disabled'});
      expect(bodies[0]['temperature'], 0.65);
      expect(flashRes.cacheMetrics?.providerLabel, 'DeepSeek');
      expect(flashRes.cacheMetrics?.promptTokens, 1000);
      expect(flashRes.cacheMetrics?.cachedTokens, 800);
      expect(flashRes.cacheMetrics?.hitRatePercent, '80%');

      final proRes = await client.generate(
        config: flashCfg.copyWith(llmModel: 'deepseek-v4-pro'),
        prompt: const StructuredPromptPayload(
          staticPrefix: '固定系统规则',
          dynamicSuffix: '深度复盘',
        ),
      );
      expect(bodies[1].containsKey('thinking'), isFalse);
      expect(bodies[1].containsKey('temperature'), isFalse);
      expect(proRes.text, '# DeepSeek 日记\n\n干净正文');
      expect(proRes.text, isNot(contains('内部思考')));
    });

    test(
      'testConnectivity extracts structured JSON error message on 401',
      () async {
        final mockClient = MockClient((http.Request req) async {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, Object?>{
                'error': <String, Object?>{
                  'message': 'Authentication Fails, Your api key is invalid',
                },
              }),
            ),
            401,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        });
        final client = LlmProviderClient(httpClient: mockClient);
        final res = await client.testConnectivity(
          ProviderProfileConfig.defaultsFor(AiProviderId.deepseek)
              .copyWith(apiKey: 'bad-ds'),
        );
        expect(res.ok, isFalse);
        expect(res.message, contains('401'));
        expect(res.message, contains('Authentication Fails'));
      },
    );

    test(
      'DailyNoteGenerator strips markdown code fences before extracting title',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        final bus = AgentBus();
        addTearDown(db.close);
        addTearDown(bus.dispose);

        await db.createConversation(
          id: 'conv-1',
          startedAt: DateTime(2026, 12, 27, 10, 0),
          avatarType: 'aura',
        );
        await db.insertMessage(
          id: 'msg-1',
          conversationId: 'conv-1',
          role: 'user',
          transcript: '今天完成了记事本设计',
          createdAt: DateTime(2026, 12, 27, 10, 5),
        );

        final mockClient = MockClient((http.Request req) async {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, Object?>{
                'choices': <Map<String, Object?>>[
                  <String, Object?>{
                    'message': <String, Object?>{
                      'content': '```markdown\n# 围栏剥离标题\n\n- [ ] 明早复核\n```',
                    },
                  },
                ],
              }),
            ),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        });

        final generator = DailyNoteGenerator(
          database: db,
          agentBus: bus,
          llmClient: LlmProviderClient(httpClient: mockClient),
        );
        final result = await generator.generateForDate(
          dateKey: '2026-12-27',
          styleId: 'warm_letter',
          avatarType: AvatarSkinType.aura,
          config: ProviderProfileConfig.defaultsFor(AiProviderId.deepseek)
              .copyWith(apiKey: 'ds-key'),
        );
        expect(result.title, '围栏剥离标题');
        expect(result.contentMarkdown, '- [ ] 明早复核');
      },
    );
  });

  group('AudioTrafficOptimizer silence gate', () {
    test(
      'forwards speech + hangover, skips prolonged silence except keep-alive',
      () {
        final gate = AudioTrafficOptimizer(
          speechThreshold: 0.05,
          hangover: const Duration(seconds: 1),
          keepAliveInterval: const Duration(seconds: 4),
        );
        final emptyPcm = Uint8List(320);
        final t0 = DateTime(2026, 12, 27, 12, 0, 0);

        expect(
          gate.shouldForwardChunk(
            enabled: true,
            pcm16Mono: emptyPcm,
            precomputedRms: 0.25,
            now: t0,
          ),
          isTrue,
        );
        // Within hangover
        expect(
          gate.shouldForwardChunk(
            enabled: true,
            pcm16Mono: emptyPcm,
            precomputedRms: 0.0,
            now: t0.add(const Duration(milliseconds: 800)),
          ),
          isTrue,
        );
        // Past hangover, before keep-alive -> skipped
        expect(
          gate.shouldForwardChunk(
            enabled: true,
            pcm16Mono: emptyPcm,
            precomputedRms: 0.0,
            now: t0.add(const Duration(milliseconds: 2200)),
          ),
          isFalse,
        );
        // At keep-alive boundary -> forwarded
        expect(
          gate.shouldForwardChunk(
            enabled: true,
            pcm16Mono: emptyPcm,
            precomputedRms: 0.0,
            now: t0.add(const Duration(milliseconds: 5200)),
          ),
          isTrue,
        );
        expect(gate.skippedChunks, 1);
        expect(gate.savingsRatio, greaterThan(0));
      },
    );

    test('detects short utterance inside 1s chunk via peak windowed RMS', () {
      // 1.0s @ 16kHz PCM16 mono with only 80ms burst of speech at 0.3 amplitude.
      final pcm = Uint8List(32000);
      final view = ByteData.sublistView(pcm);
      for (var i = 10000; i < 11280; i++) {
        view.setInt16(i * 2, 10000, Endian.little);
      }
      final rms = AudioTrafficOptimizer.computePcm16Rms(pcm);
      expect(rms, greaterThan(0.5));
    });
  });
}
