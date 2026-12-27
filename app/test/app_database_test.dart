import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:omni_nook/core/bus/agent_bus.dart';
import 'package:omni_nook/core/llm/llm_provider_client.dart';
import 'package:omni_nook/core/notes/daily_note_generator.dart';
import 'package:omni_nook/domain/models/app_settings.dart';
import 'package:omni_nook/domain/models/avatar_models.dart';
import 'package:omni_nook/domain/models/provider_models.dart';
import 'package:omni_nook/duflex/camera_frame_sampler.dart';
import 'package:omni_nook/duflex/foreground_memory_assembler.dart';
import 'package:omni_nook/storage/app_database.dart';

void main() {
  group('AppDatabase & DailyNoteGenerator real LLM persistence', () {
    late AppDatabase db;
    late AgentBus bus;
    late DailyNoteGenerator generator;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      bus = AgentBus();
      final mockHttp = MockClient((http.Request req) async {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'candidates': <Map<String, Object?>>[
                <String, Object?>{
                  'content': <String, Object?>{
                    'parts': <Map<String, String>>[
                      <String, String>{
                        'text':
                            '# 架构联调记录\n\n### 今日要点\n- 完成了 Omni-Nook 多服务商架构接入',
                      },
                    ],
                  },
                },
              ],
              'usageMetadata': <String, Object?>{
                'promptTokenCount': 500,
                'cachedContentTokenCount': 300,
                'candidatesTokenCount': 40,
              },
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });
      generator = DailyNoteGenerator(
        database: db,
        agentBus: bus,
        llmClient: LlmProviderClient(httpClient: mockHttp),
      );
    });

    tearDown(() async {
      await bus.dispose();
      await db.close();
    });

    test('rejects note generation without API key or messages', () async {
      final today = DailyNoteGenerator.todayDateKey();
      expect(
        () => generator.generateForDate(
          dateKey: today,
          styleId: 'warm_letter',
          avatarType: AvatarSkinType.aura,
          config: ProviderProfileConfig.defaultsFor(AiProviderId.google),
        ),
        throwsA(isA<StateError>()),
      );

      final configured = ProviderProfileConfig.defaultsFor(AiProviderId.google)
          .copyWith(apiKey: 'g-test-key');
      expect(
        () => generator.generateForDate(
          dateKey: today,
          styleId: 'warm_letter',
          avatarType: AvatarSkinType.aura,
          config: configured,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test(
      'seeds 3 builtin styles, generates note via LLM, searches & clears',
      () async {
        final styles = await db.getAllNoteStyles();
        expect(
          styles.map((NoteStyle s) => s.id),
          containsAll(<String>['warm_letter', 'bullet_journal', 'prose_diary']),
        );

        final today = DailyNoteGenerator.todayDateKey();
        await db.createConversation(
          id: 'conv-1',
          startedAt: DateTime.now(),
          avatarType: AvatarSkinType.pet.id,
        );
        await db.insertMessage(
          id: 'msg-1',
          conversationId: 'conv-1',
          role: 'user',
          transcript: '今天完成了 Omni-Nook 多服务商架构接入',
          createdAt: DateTime.now(),
          hadCameraFrame: true,
        );

        final generated = await generator.generateForDate(
          dateKey: today,
          styleId: 'bullet_journal',
          avatarType: AvatarSkinType.pet,
          config: ProviderProfileConfig.defaultsFor(AiProviderId.google)
              .copyWith(apiKey: 'g-test-key'),
        );
        expect(generated.title, '架构联调记录');
        expect(generated.providerDisplayName, 'Google Gemini');
        expect(generated.cacheMetrics?.hitRatePercent, '60%');

        final matched = await db
            .watchAllDailyNotes(searchQuery: 'Omni-Nook')
            .first;
        expect(matched, hasLength(1));

        final assembler = ForegroundMemoryAssembler(database: db);
        final structured = await assembler.buildStructuredPrompt(
          activeAvatar: AvatarSkinType.pet,
          settings: AppSettings(),
        );
        expect(structured.staticPrefix, isNotEmpty);
        expect(structured.semiStaticContext, contains('架构联调记录'));

        final exported = await db.exportAllNotesAsMarkdown();
        expect(exported, contains('架构联调记录'));

        await db.clearAllUserData();
        final stats = await db.getStorageStats();
        expect(stats.conversationCount, 0);
        expect(stats.messageCount, 0);
        expect(stats.noteCount, 0);
      },
    );
  });

  group(
    'CameraFrameSampler DuFlex throttling & static-scene deduplication',
    () {
      test(
        'throttles 1fps, skips static scenes, emits on change or high-detail',
        () {
          final sampler = CameraFrameSampler();
          final imgA = img.Image(width: 1200, height: 900);
          img.fill(imgA, color: img.ColorRgb8(20, 40, 80));
          final bytesA = Uint8List.fromList(img.encodePng(imgA));

          final imgB = img.Image(width: 1200, height: 900);
          img.fill(imgB, color: img.ColorRgb8(220, 180, 120));
          final bytesB = Uint8List.fromList(img.encodePng(imgB));

          final t0 = DateTime(2026, 12, 27, 10, 0, 0);
          expect(sampler.compressAndTrack(bytesA, now: t0), isNotNull);

          // 300ms later -> throttled
          expect(
            sampler.compressAndTrack(
              bytesB,
              now: t0.add(const Duration(milliseconds: 300)),
            ),
            isNull,
          );

          // 1.5s later, identical frame -> deduplicated
          expect(
            sampler.compressAndTrack(
              bytesA,
              now: t0.add(const Duration(milliseconds: 1500)),
            ),
            isNull,
          );

          // 2.6s later, drastically changed frame -> emitted
          expect(
            sampler.compressAndTrack(
              bytesB,
              now: t0.add(const Duration(milliseconds: 2600)),
            ),
            isNotNull,
          );

          // High-detail focus request overrides throttle & dedup
          sampler.requestHighDetailFrame();
          expect(
            sampler.compressAndTrack(
              bytesB,
              now: t0.add(const Duration(milliseconds: 2900)),
            ),
            isNotNull,
          );
        },
      );

      test('keeps app/shaders/aura_orb.frag synced with assets/shaders/aura_orb.frag', () {
        final appShader = File('shaders/aura_orb.frag');
        final sharedShader = File('../assets/shaders/aura_orb.frag');
        if (sharedShader.existsSync()) {
          expect(appShader.existsSync(), isTrue);
          expect(appShader.readAsStringSync(), sharedShader.readAsStringSync());
        }
      });
    },
  );
}
