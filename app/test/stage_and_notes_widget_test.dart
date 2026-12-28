import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omni_nook/app.dart';
import 'package:omni_nook/core/cache/prompt_cache_optimizer.dart';
import 'package:omni_nook/core/llm/llm_provider_client.dart';
import 'package:omni_nook/core/protocol/o5_events.dart';
import 'package:omni_nook/core/session/realtime_session_client.dart';
import 'package:omni_nook/core/session/realtime_session_registry.dart';
import 'package:omni_nook/domain/models/app_settings.dart';
import 'package:omni_nook/domain/models/call_models.dart';
import 'package:omni_nook/domain/models/provider_models.dart';
import 'package:omni_nook/presentation/providers/app_providers.dart';
import 'package:omni_nook/storage/app_database.dart';
import 'package:omni_nook/storage/secure_config_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestRealtimeClient implements RealtimeSessionClient {
  _TestRealtimeClient({
    this.emitInitBannerBeforeConnect = false,
    this.continuousClock = false,
  });

  final bool emitInitBannerBeforeConnect;
  final bool continuousClock;
  final List<Uint8List> sentAudioUnits = <Uint8List>[];
  List<O5ToolDefinition> lastConnectedTools = const <O5ToolDefinition>[];
  int connectCount = 0;
  final StreamController<SessionInboundUpdate> _updates =
      StreamController<SessionInboundUpdate>.broadcast();

  @override
  AiProviderId get providerId => AiProviderId.google;

  @override
  int get preferredInputSampleRate => 16000;

  @override
  int get preferredOutputSampleRate => 24000;

  @override
  int get audioUnitChunkBytes => 6400;

  @override
  bool get requiresContinuousAudioClock => continuousClock;

  @override
  Stream<SessionInboundUpdate> get updates => _updates.stream;

  @override
  Future<void> connect({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required List<O5ToolDefinition> tools,
    bool enablePromptCaching = true,
  }) async {
    connectCount += 1;
    lastConnectedTools = tools;
    if (emitInitBannerBeforeConnect) {
      _updates.add(
        const SessionInboundUpdate(
          connectionState: CallConnectionState.connecting,
          statusBanner: '正在初始化 MiniCPM-o 5.5 会话…',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    _updates.add(
      const SessionInboundUpdate(
        connectionState: CallConnectionState.connected,
        readyForMedia: true,
      ),
    );
  }

  @override
  Future<void> sendAudioUnit({
    required Uint8List pcm16Mono16k,
    bool forceListen = false,
    String? jpegFrameBase64,
  }) async {
    sentAudioUnits.add(pcm16Mono16k);
  }

  @override
  Future<void> sendTextMessage(String text) async {
    _updates
      ..add(const SessionInboundUpdate(aiTextDelta: '收到你的想法啦'))
      ..add(const SessionInboundUpdate(aiTurnFinished: true));
  }

  @override
  Future<void> sendToolResult({
    required String toolCallId,
    required String result,
  }) async {}

  @override
  Future<void> triggerBargeIn() async {
    _updates.add(const SessionInboundUpdate(serverInterrupted: true));
  }

  @override
  Future<void> disconnect() async {
    _updates.add(
      const SessionInboundUpdate(connectionState: CallConnectionState.idle),
    );
  }
}

Future<void> _pumpTransition(WidgetTester tester, [int ms = 400]) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
  await tester.pump();
}

Future<void> _flushRealAsync(WidgetTester tester, [int ms = 80]) async {
  await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
  await tester.pump();
}

Future<void> _scrollToAndPump(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 10; i++) {
    if (finder.evaluate().isNotEmpty) {
      final rect = tester.getRect(finder);
      if (rect.top >= 120 && rect.bottom <= 840) {
        await _pumpTransition(tester, 120);
        return;
      }
      final dy = rect.top < 120 ? 180.0 : -180.0;
      await tester.drag(find.byType(ListView).first, Offset(0, dy));
    } else {
      await tester.drag(find.byType(ListView).first, const Offset(0, -220));
    }
    await _pumpTransition(tester, 120);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'Zero-Dial Stage -> Plugin Hub Hot-Toggle -> Dual-Gesture Presence -> Scrapbook & Energy Schedule full suite',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final memoryDb = AppDatabase(NativeDatabase.memory());
      final configStore = SecureConfigStore(secretVault: InMemorySecretVault());
      final fakeClient = _TestRealtimeClient();
      final requestedUrls = <String>[];
      final mockHttp = MockClient((http.Request req) async {
        requestedUrls.add(req.url.toString());
        final bodyStr = req.body;
        // Sidecar T2 co-processor JSON vs Daily Scrapbook Markdown
        if (bodyStr.contains('后台插件协处理器')) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, Object?>{
                'choices': <Map<String, Object?>>[
                  <String, Object?>{
                    'message': <String, Object?>{'content': '{"actions":[]}'},
                  },
                ],
              }),
            ),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'choices': <Map<String, Object?>>[
                <String, Object?>{
                  'message': <String, Object?>{
                    'content':
                        '# DeepSeek 复盘信\n\n很高兴听到你工作推进顺利！\n\n- [ ] 明天测试语音',
                  },
                },
              ],
              'usage': <String, Object?>{
                'prompt_cache_hit_tokens': 700,
                'prompt_cache_miss_tokens': 300,
                'completion_tokens': 40,
              },
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(memoryDb),
            secureConfigStoreProvider.overrideWithValue(configStore),
            realtimeSessionRegistryProvider.overrideWithValue(
              RealtimeSessionRegistry(
                builders: <AiProviderId, RealtimeSessionBuilder>{
                  AiProviderId.google: (_) => fakeClient,
                },
              ),
            ),
            llmProviderClientProvider.overrideWithValue(
              LlmProviderClient(httpClient: mockHttp),
            ),
          ],
          child: const OmniNookApp(),
        ),
      );
      await _flushRealAsync(tester);
      await _pumpTransition(tester, 150);

      // 1. Starts in unmistakable disconnected/resting state (0 cloud connections!)
      expect(fakeClient.connectCount, 0);
      expect(
        find.byKey(const Key('avatar_sleeping_zzz_badge')),
        findsOneWidget,
      );
      expect(find.textContaining('已断开 · 小憩中'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('avatar_skin_aura')),
        findsOneWidget,
      );

      // 2. Hot-toggle plugin inside Plugin Hub -> hides/restores Stage entry
      await tester.tap(find.byKey(const Key('stage_plugins_btn')));
      await _pumpTransition(tester);
      expect(find.text('Nook 插件百宝箱'), findsOneWidget);
      await tester.tap(find.byKey(const Key('plugin_toggle_energy_schedule')));
      await _flushRealAsync(tester, 80);
      await _pumpTransition(tester, 200);
      Navigator.of(tester.element(find.text('Nook 插件百宝箱'))).pop();
      await _pumpTransition(tester);
      expect(find.byKey(const Key('stage_schedule_btn')), findsNothing);

      // Re-enable Energy Schedule & open Energy Schedule page
      await tester.tap(find.byKey(const Key('stage_plugins_btn')));
      await _pumpTransition(tester, 500);
      await tester.tap(find.byKey(const Key('plugin_toggle_energy_schedule')));
      await _flushRealAsync(tester, 80);
      await _pumpTransition(tester, 200);
      await tester.tap(find.byKey(const Key('plugin_open_energy_schedule')));
      await _pumpTransition(tester, 600);
      expect(find.text('能量自适应日程'), findsOneWidget);
      await tester.tap(find.byKey(const Key('energy_level_btn_2')));
      await _flushRealAsync(tester, 80);
      await tester.tap(find.byTooltip('Back'));
      await _pumpTransition(tester, 600);
      expect(find.textContaining('日程 2/5'), findsOneWidget);

      // 3. Switch avatar to Cute Pet
      await tester.tap(find.byKey(const Key('stage_avatar_switch_btn')));
      await _pumpTransition(tester);
      expect(
        find.byKey(const ValueKey<String>('avatar_skin_pet')),
        findsOneWidget,
      );

      // 4. Without API Key, short-tapping presence capsule opens guide sheet -> Settings
      await tester.tap(find.byKey(const Key('stage_presence_btn')));
      await _pumpTransition(tester);
      expect(find.text('还未配置 Google Gemini'), findsOneWidget);
      await tester.tap(find.byKey(const Key('guide_open_settings_btn')));
      await _pumpTransition(tester);

      // 5. Configure Google realtime + independent DeepSeek notes
      await tester.tap(find.text('白天'));
      await _flushRealAsync(tester, 60);
      await _pumpTransition(tester, 200);
      await tester.enterText(
        find.byKey(const Key('settings_primary_api_key_field')),
        'AIzaTestKey123',
      );
      await _scrollToAndPump(
        tester,
        find.byKey(const Key('settings_separate_note_provider_switch')),
      );
      await tester.tap(
        find.byKey(const Key('settings_separate_note_provider_switch')),
      );
      await _flushRealAsync(tester, 60);
      await _pumpTransition(tester, 250);
      await _scrollToAndPump(
        tester,
        find.byKey(const Key('note_provider_chip_deepseek')),
      );
      await tester.tap(find.byKey(const Key('note_provider_chip_deepseek')));
      await _flushRealAsync(tester, 60);
      await _pumpTransition(tester, 250);
      await _scrollToAndPump(
        tester,
        find.byKey(const Key('settings_note_api_key_field')),
      );
      await tester.enterText(
        find.byKey(const Key('settings_note_api_key_field')),
        'sk-deepseek-test',
      );
      await _scrollToAndPump(
        tester,
        find.byKey(const Key('settings_save_keys_btn')),
      );
      await tester.tap(find.byKey(const Key('settings_save_keys_btn')));
      await _flushRealAsync(tester, 100);
      await _pumpTransition(tester, 250);

      // 6. Return to Stage -> Short-pet enters Continuous Dialogue Mode!
      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('settings_save_keys_btn'))),
      ).clearSnackBars();
      await tester.tap(find.byTooltip('Back'));
      await _pumpTransition(tester);
      await tester.tap(find.byKey(const Key('stage_presence_btn')));
      for (var i = 0; i < 6; i++) {
        await _flushRealAsync(tester, 60);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.textContaining('持续对话中'), findsOneWidget);
      expect(find.byKey(const Key('avatar_sleeping_zzz_badge')), findsNothing);
      expect(
        fakeClient.lastConnectedTools.map((t) => t.name),
        containsAll(<String>[
          'recall_user_memory',
          'capture_scrapbook_moment',
          'propose_energy_rebalance',
        ]),
      );

      // Send text in drawer, then tap to end dialogue & return to resting
      await tester.tap(find.byKey(const Key('stage_drawer_handle')));
      await _pumpTransition(tester);
      await tester.enterText(
        find.byKey(const Key('drawer_text_input')),
        '今天工作推进很顺利',
      );
      await tester.tap(find.byKey(const Key('drawer_send_btn')));
      for (var i = 0; i < 4; i++) {
        await _flushRealAsync(tester, 60);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('今天工作推进很顺利'), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const Key('drawer_send_btn'))))
          .pop();
      await _pumpTransition(tester, 600);
      await tester.tap(find.byKey(const Key('stage_presence_btn')));
      for (var i = 0; i < 6; i++) {
        await _flushRealAsync(tester, 60);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.textContaining('已断开 · 小憩中'), findsOneWidget);

      // 7. Long-press presence capsule enters Smart Auto-End Local Sensing (0 cloud connect!)
      final connectsBeforeSmart = fakeClient.connectCount;
      await tester.longPress(find.byKey(const Key('stage_presence_btn')));
      for (var i = 0; i < 6; i++) {
        await _flushRealAsync(tester, 50);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.textContaining('智能感应待命 · 0云消耗'), findsOneWidget);
      expect(fakeClient.connectCount, connectsBeforeSmart);
      // Stop sensing cleanly
      await tester.tap(find.byKey(const Key('stage_presence_btn')));
      for (var i = 0; i < 6; i++) {
        await _flushRealAsync(tester, 50);
        await tester.pump(const Duration(milliseconds: 50));
      }

      // 8. Open Cute Flip-Book Scrapbook & generate today's scrapbook via DeepSeek
      await tester.tap(find.byKey(const Key('stage_notes_btn')));
      await _flushRealAsync(tester, 100);
      await _pumpTransition(tester);

      await tester.tap(find.byKey(const Key('notes_generate_today_btn')));
      await _flushRealAsync(tester, 150);
      await _pumpTransition(tester, 350);
      expect(requestedUrls.last, 'https://api.deepseek.com/chat/completions');
      expect(find.textContaining('DeepSeek 复盘信'), findsAtLeastNWidgets(1));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(memoryDb.close);
    },
  );

  testWidgets(
    'clears init status banner upon connected and shows clean note error text',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1206, 2622);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final memoryDb = AppDatabase(NativeDatabase.memory());
      final fakeClient = _TestRealtimeClient(
        emitInitBannerBeforeConnect: true,
        continuousClock: true,
      );
      final fakeRegistry = RealtimeSessionRegistry(
        builders: <AiProviderId, RealtimeSessionBuilder>{
          AiProviderId.google: (_) => fakeClient,
          AiProviderId.minicpm: (_) => fakeClient,
        },
      );
      final mockHttp = MockClient((http.Request request) async {
        return http.Response(
          jsonEncode(<String, Object?>{
            'error': <String, Object?>{
              'code': 'model_not_found',
              'message': '模型不可用',
            },
          }),
          404,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });
      final vault = InMemorySecretVault();
      final store = SecureConfigStore(secretVault: vault);
      await tester.runAsync(() async {
        await store.save(
          ProviderProfileConfig.defaultsFor(AiProviderId.minicpm)
              .copyWith(apiKey: 'sk-test-minicpm')
              .let(
                (ProviderProfileConfig p) => AppSettings(
                  activeProvider: AiProviderId.minicpm,
                  providerProfiles: <AiProviderId, ProviderProfileConfig>{
                    AiProviderId.minicpm: p,
                  },
                ),
              ),
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(memoryDb),
            secureConfigStoreProvider.overrideWithValue(store),
            realtimeSessionRegistryProvider.overrideWithValue(fakeRegistry),
            llmProviderClientProvider.overrideWithValue(
              LlmProviderClient(httpClient: mockHttp),
            ),
          ],
          child: const OmniNookApp(),
        ),
      );
      await _flushRealAsync(tester, 120);
      await _pumpTransition(tester);

      // Start continuous dialogue -> emits init banner, then connected -> banner MUST clear!
      await tester.tap(find.byKey(const Key('stage_presence_btn')));
      for (var i = 0; i < 8; i++) {
        await _flushRealAsync(tester, 50);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.textContaining('持续对话中'), findsOneWidget);
      expect(find.text('正在初始化 MiniCPM-o 5.5 会话…'), findsNothing);

      // Stop to rest and test Daily Notes error strips raw Exception/Bad state prefix
      await tester.tap(find.byKey(const Key('stage_presence_btn')));
      await _flushRealAsync(tester, 80);
      await _pumpTransition(tester, 200);

      await tester.tap(find.byKey(const Key('stage_notes_btn')));
      await _flushRealAsync(tester, 100);
      await _pumpTransition(tester);

      await tester.tap(find.byKey(const Key('notes_generate_today_btn')));
      await _flushRealAsync(tester, 120);
      await _pumpTransition(tester, 300);

      expect(find.textContaining('Bad state:'), findsNothing);
      expect(find.textContaining('Exception:'), findsNothing);
      expect(find.textContaining('暂无对话'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(memoryDb.close);
    },
  );
}

extension _LetExt<T> on T {
  R let<R>(R Function(T value) block) => block(this);
}
