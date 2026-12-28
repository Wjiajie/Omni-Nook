import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:omni_nook/core/bus/agent_bus.dart';
import 'package:omni_nook/core/cache/prompt_cache_optimizer.dart';
import 'package:omni_nook/core/llm/llm_provider_client.dart';
import 'package:omni_nook/core/notes/daily_note_generator.dart';
import 'package:omni_nook/core/plugins/nook_plugin_contract.dart';
import 'package:omni_nook/core/plugins/plugin_registry.dart';
import 'package:omni_nook/domain/models/app_settings.dart';
import 'package:omni_nook/domain/models/avatar_models.dart';
import 'package:omni_nook/domain/models/provider_models.dart';
import 'package:omni_nook/duflex/foreground_memory_assembler.dart';
import 'package:omni_nook/plugins/memory/hybrid_memory_engine.dart';
import 'package:omni_nook/plugins/memory/memory_soul_plugin.dart';
import 'package:omni_nook/plugins/memory/pet_soul_store.dart';
import 'package:omni_nook/plugins/schedule/energy_schedule_plugin.dart';
import 'package:omni_nook/plugins/schedule/native_calendar_bridge.dart';
import 'package:omni_nook/plugins/scrapbook/scrapbook_plugin.dart';
import 'package:omni_nook/storage/app_database.dart';

void main() {
  group('NookPluginRegistry hot-plugging, KV cache stability & T2 Sidecar', () {
    late AppDatabase db;
    late AgentBus bus;
    late LlmProviderClient llmClient;
    late MemorySoulPlugin memoryPlugin;
    late ScrapbookPlugin scrapbookPlugin;
    late EnergySchedulePlugin schedulePlugin;
    late NookPluginRegistry registry;
    late PluginRuntimeContext ctx;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      bus = AgentBus();
      final mockHttp = MockClient((http.Request req) async {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'choices': <Map<String, Object?>>[
                <String, Object?>{
                  'message': <String, String>{
                    'content': '{"actions":[{"tool":"upsert_user_preference","args":{"category":"preference","fact_key":"咖啡偏好","fact_value":"热燕麦拿铁"}}]}',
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
      llmClient = LlmProviderClient(httpClient: mockHttp);

      final soulStore = PetSoulStore(
        database: db,
        baseDirectoryResolver: () async => null,
      );
      final memoryEngine = HybridMemoryEngine(database: db);
      memoryPlugin = MemorySoulPlugin(
        soulStore: soulStore,
        memoryEngine: memoryEngine,
      );
      scrapbookPlugin = ScrapbookPlugin(
        noteGenerator: DailyNoteGenerator(
          database: db,
          agentBus: bus,
          llmClient: llmClient,
        ),
        baseDirectoryResolver: () async => null,
      );
      schedulePlugin = EnergySchedulePlugin(
        database: db,
        calendarBridge: NativeCalendarBridge(),
      );

      registry = NookPluginRegistry(
        database: db,
        agentBus: bus,
        initialPlugins: <NookPlugin>[
          memoryPlugin,
          scrapbookPlugin,
          schedulePlugin,
        ],
      );

      final settings = AppSettings(
        activeProvider: AiProviderId.deepseek,
        providerProfiles: <AiProviderId, ProviderProfileConfig>{
          AiProviderId.deepseek: ProviderProfileConfig.defaultsFor(
            AiProviderId.deepseek,
          ).copyWith(apiKey: 'ds-test'),
        },
      );
      ctx = PluginRuntimeContext(
        database: db,
        agentBus: bus,
        llmClient: llmClient,
        settings: settings,
        activeAvatar: AvatarSkinType.pet,
      );
    });

    tearDown(() async {
      await registry.dispose();
      await bus.dispose();
      await db.close();
    });

    test('toggling plugins dynamically adds/removes tools & blocks disabled dispatch', () async {
      await registry.hydrate(ctx);
      final initialContext = await registry.assembleContext(ctx);
      final initialToolNames = initialContext.realtimeTools
          .map((t) => t.name)
          .toSet();

      expect(
        initialToolNames,
        containsAll(<String>[
          'recall_user_memory',
          'upsert_user_preference',
          'update_pet_soul',
          'capture_scrapbook_moment',
          'compile_daily_scrapbook',
          'propose_energy_rebalance',
        ]),
      );

      // Disable Energy Schedule plugin -> disappears from Agent tools & blocked
      await registry.setPluginEnabled(
        pluginId: EnergySchedulePlugin.pluginId,
        enabled: false,
        ctx: ctx,
      );
      final afterDisable = await registry.assembleContext(ctx);
      expect(
        afterDisable.realtimeTools.any(
          (t) => t.name == 'propose_energy_rebalance',
        ),
        isFalse,
      );

      final blocked = await registry.dispatchToolCall(
        toolName: 'propose_energy_rebalance',
        argsRawJson: '{"energy_level":2}',
        ctx: ctx,
      );
      expect(blocked.ok, isFalse);
      expect(blocked.errorMessage, contains('disabled'));
    });

    test(
      'preserves deterministic staticPrefix fingerprint for KV Prefix Cache',
      () async {
        final optimizer = PromptCacheOptimizer();
        final assembler = ForegroundMemoryAssembler(
          database: db,
          pluginRegistry: registry,
          agentBus: bus,
          llmClient: llmClient,
        );

        final b1 = await assembler.buildSessionBundle(
          activeAvatar: AvatarSkinType.pet,
          settings: ctx.settings,
        );
        final b2 = await assembler.buildSessionBundle(
          activeAvatar: AvatarSkinType.aura,
          settings: ctx.settings,
        );

        expect(
          optimizer.computeFingerprint(b1.prompt.staticPrefix),
          optimizer.computeFingerprint(b2.prompt.staticPrefix),
        );
        expect(
          optimizer.computeFingerprint(b1.prompt.semiStaticContext),
          optimizer.computeFingerprint(b2.prompt.semiStaticContext),
        );
      },
    );

    test(
      'T2 Sidecar Co-Processor updates preferences from natural dialogue',
      () async {
        await registry.hydrate(ctx);
        final results = await registry.runSidecarTurnPipeline(
          snapshot: const ConversationEvalSnapshot(
            dateKey: '2026-12-28',
            userText: '最近胃不太舒服，戒掉冰美式了，以后我都改喝热燕麦拿铁',
            assistantText: '好呀，我帮你记下来，以后提醒你喝温热的燕麦拿铁。',
          ),
          ctx: ctx,
        );
        expect(results, isNotEmpty);
        expect(results.first.ok, isTrue);

        final facts = await db.getActiveUserFacts();
        expect(
          facts.any((f) => f.factKey == '咖啡偏好' && f.factValue == '热燕麦拿铁'),
          isTrue,
        );
      },
    );
  });

  group('Memory & Pet Soul Plugin (PET_SOUL.md + Supersede + Hybrid FTS5/Vector RRF)', () {
    late AppDatabase db;
    late PetSoulStore soulStore;
    late HybridMemoryEngine engine;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      soulStore = PetSoulStore(
        database: db,
        baseDirectoryResolver: () async => null,
      );
      engine = HybridMemoryEngine(database: db);
    });

    tearDown(() async => db.close());

    test(
      'edits PET_SOUL.md sections and restores previous revision cleanly',
      () async {
        final initial = await soulStore.loadMarkdown();
        expect(initial, contains('PET_SOUL.md'));
        final history0 = await soulStore.listHistory();
        expect(history0, hasLength(1));

        await soulStore.patchSection(
          sectionHeading: '基础身份与称呼',
          entryLine: '主人起的小名：团子',
          changeNote: '给宠物起名团子',
        );
        final updated = await soulStore.loadMarkdown();
        expect(updated, contains('主人起的小名：团子'));

        await soulStore.restoreRevision(history0.first.id);
        final restored = await soulStore.loadMarkdown();
        expect(restored, isNot(contains('主人起的小名：团子')));
      },
    );

    test(
      'supersedes stale conflicting user preferences instead of duplicating',
      () async {
        final first = await engine.upsertPreference(
          category: 'preference',
          factKey: '咖啡偏好',
          factValue: '冰美式',
        );
        expect(first.superseded, isNull);

        final second = await engine.upsertPreference(
          category: 'preference',
          factKey: '咖啡偏好',
          factValue: '热燕麦拿铁',
        );
        expect(second.superseded?.factValue, '冰美式');
        expect(second.saved.factValue, '热燕麦拿铁');

        final active = await db.getActiveUserFacts();
        expect(active.where((f) => f.factKey == '咖啡偏好'), hasLength(1));
        expect(active.single.factValue, '热燕麦拿铁');

        final history = await db.getUserFactHistory('咖啡偏好');
        expect(history, hasLength(2));
        expect(history.any((f) => f.status == 'superseded'), isTrue);
      },
    );

    test('Hybrid RAG merges SQLite FTS5 BM25 + Float32 cosine vectors via RRF', () async {
      Future<List<double>?> fakeEmbed(String text) async {
        // Simple semantic subspace: [travel, fitness, work, food]
        if (text.contains('杭州') || text.contains('西湖') || text.contains('出差')) {
          return <double>[0.95, 0.05, 0.25, 0.05];
        }
        if (text.contains('跑步') || text.contains('配速') || text.contains('运动')) {
          return <double>[0.05, 0.98, 0.05, 0.05];
        }
        return <double>[0.05, 0.05, 0.1, 0.98];
      }

      await engine.recordEpisode(
        dateKey: '2026-12-20',
        summary: '去杭州西湖边见了重要客户，聊得很开心',
        keywords: '杭州 西湖 客户',
        emotionTag: '愉悦',
        embedderOverride: fakeEmbed,
      );
      await engine.recordEpisode(
        dateKey: '2026-12-24',
        summary: '夜跑五公里，配速稳定心情舒畅',
        keywords: '夜跑 配速 运动',
        emotionTag: '放松',
        embedderOverride: fakeEmbed,
      );

      // Query hits both FTS5 ("杭州") AND dense vector ([travel]) -> top RRF rank
      final hits = await engine.searchHybrid(
        '杭州客户',
        embedderOverride: fakeEmbed,
      );
      expect(hits, isNotEmpty);
      expect(hits.first.content, contains('杭州西湖'));
      expect(hits.first.matchedByFts, isTrue);
      expect(hits.first.matchedByVector, isTrue);

      // Pure semantic query (no exact CJK keyword overlap: "出差" vs "杭州西湖") still recalls via vector!
      final semanticHits = await engine.searchHybrid(
        '出差',
        embedderOverride: fakeEmbed,
      );
      expect(semanticHits, isNotEmpty);
      expect(semanticHits.first.content, contains('杭州西湖'));
      expect(semanticHits.first.matchedByVector, isTrue);
    });
  });

  group('Scrapbook Moments & Energy Schedule Rebalance Plugins', () {
    late AppDatabase db;
    late AgentBus bus;
    late ScrapbookPlugin scrapbook;
    late EnergySchedulePlugin schedule;
    late PluginRuntimeContext ctx;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      bus = AgentBus();
      final llm = LlmProviderClient();
      scrapbook = ScrapbookPlugin(
        noteGenerator: DailyNoteGenerator(
          database: db,
          agentBus: bus,
          llmClient: llm,
        ),
        baseDirectoryResolver: () async => null,
      );
      schedule = EnergySchedulePlugin(
        database: db,
        calendarBridge: NativeCalendarBridge(),
      );
      ctx = PluginRuntimeContext(
        database: db,
        agentBus: bus,
        llmClient: llm,
        settings: AppSettings(),
        activeAvatar: AvatarSkinType.pet,
        latestCameraFrameBase64: base64Encode(const <int>[1, 2, 3, 4]),
      );
    });

    tearDown(() async {
      await bus.dispose();
      await db.close();
    });

    test(
      'Scrapbook captures camera polaroid moment and publishes bus notice',
      () async {
        final busEvents = <BusMessage>[];
        final sub = bus.stream.listen(busEvents.add);
        addTearDown(sub.cancel);

        final tool = scrapbook.buildAgentTools().firstWhere(
          (t) => t.name == 'capture_scrapbook_moment',
        );
        final res = await tool.handler(<String, Object?>{
          'caption': '雨后窗边热拿铁',
          'quote': '慢下来的一刻真治愈',
          'mood_tag': '治愈',
          'include_camera_frame': true,
        }, ctx);

        expect(res.ok, isTrue);
        expect(res.data['hasPhoto'], isTrue);
        final moments = await db.getScrapbookMomentsForDate(
          DailyNoteGenerator.todayDateKey(),
        );
        expect(moments, hasLength(1));
        expect(moments.single.caption, '雨后窗边热拿铁');
        expect(moments.single.imageBase64Thumb, isNotNull);
        expect(
          busEvents.any((e) => e.topic == BusTopics.scrapbookMomentCaptured),
          isTrue,
        );
      },
    );

    test('Energy Schedule protects fixed tasks, defers high-cost flexible tasks, and adds recovery block', () async {
      final today = DailyNoteGenerator.todayDateKey();
      await db.upsertScheduleBlock(
        id: 'b-fixed',
        dateKey: today,
        title: '下午项目汇报',
        energyCost: 'high',
        flexibility: 'fixed',
      );
      await db.upsertScheduleBlock(
        id: 'b-flex-high',
        dateKey: today,
        title: '深度代码重构',
        energyCost: 'high',
        flexibility: 'flexible',
      );
      await db.upsertScheduleBlock(
        id: 'b-optional',
        dateKey: today,
        title: '整理旧报销单',
        energyCost: 'low',
        flexibility: 'optional',
      );

      final rebalanceTool = schedule.buildAgentTools().firstWhere(
        (t) => t.name == 'propose_energy_rebalance',
      );
      final res = await rebalanceTool.handler(<String, Object?>{
        'energy_level': 2,
        'mood_note': '昨晚没睡好有点累',
      }, ctx);

      expect(res.ok, isTrue);
      final proposalId = res.data['proposalId'] as String;
      final applied = await schedule.applyRebalanceProposal(proposalId);
      expect(applied, isTrue);

      final todayAfter = await db.getScheduleBlocksForDate(today);
      // Fixed task remains today, flexible high-cost & optional deferred, recovery block inserted!
      expect(todayAfter.any((b) => b.id == 'b-fixed'), isTrue);
      expect(todayAfter.any((b) => b.id == 'b-flex-high'), isFalse);
      expect(todayAfter.any((b) => b.id == 'b-optional'), isFalse);
      expect(todayAfter.any((b) => b.title.contains('留白喘息')), isTrue);
    });
  });
}
