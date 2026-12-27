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
import 'package:omni_nook/domain/models/call_models.dart';
import 'package:omni_nook/domain/models/provider_models.dart';
import 'package:omni_nook/presentation/providers/app_providers.dart';
import 'package:omni_nook/storage/app_database.dart';
import 'package:omni_nook/storage/secure_config_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestRealtimeClient implements RealtimeSessionClient {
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
  Stream<SessionInboundUpdate> get updates => _updates.stream;

  @override
  Future<void> connect({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required List<O5ToolDefinition> tools,
    bool enablePromptCaching = true,
  }) async {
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
  }) async {}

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

Future<void> _pumpTransition(WidgetTester tester, [int ms = 500]) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
  await tester.pump();
}

Future<void> _flushRealAsync(WidgetTester tester, [int ms = 80]) async {
  await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
  await tester.pump();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'Stage -> Avatar switch -> No-demo API guide -> Settings multi-provider -> Real call -> Note',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final memoryDb = AppDatabase(NativeDatabase.memory());
      final configStore = SecureConfigStore(secretVault: InMemorySecretVault());
      final fakeClient = _TestRealtimeClient();
      final mockHttp = MockClient((http.Request req) async {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'candidates': <Map<String, Object?>>[
                <String, Object?>{
                  'content': <String, Object?>{
                    'parts': <Map<String, String>>[
                      <String, String>{'text': '# 今日复盘信\n\n很高兴听到你工作推进顺利！'},
                    ],
                  },
                },
              ],
              'usageMetadata': <String, Object?>{
                'promptTokenCount': 600,
                'cachedContentTokenCount': 420,
                'candidatesTokenCount': 32,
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

      // 1. Starts directly on voice-first Stage with Google Gemini default & no demo UI
      expect(
        find.byKey(const ValueKey<String>('avatar_skin_aura')),
        findsOneWidget,
      );
      expect(find.textContaining('Gemini'), findsWidgets);
      expect(find.textContaining('演示模式'), findsNothing);

      // 2. Switch avatar to Cute Pet
      await tester.tap(find.byKey(const Key('stage_avatar_switch_btn')));
      await _pumpTransition(tester);
      expect(
        find.byKey(const ValueKey<String>('avatar_skin_pet')),
        findsOneWidget,
      );

      // 3. Without API Key, tapping Call shows real-API-only guide sheet
      await tester.tap(find.byKey(const Key('stage_call_btn')));
      await _pumpTransition(tester);
      expect(find.text('还未配置 Google Gemini'), findsOneWidget);
      expect(find.textContaining('演示模式'), findsNothing);

      // 4. Jump to Settings from guide sheet & verify provider switch + separate note toggle
      await tester.tap(find.byKey(const Key('guide_open_settings_btn')));
      await _pumpTransition(tester);
      expect(find.text('模型服务商与密钥'), findsOneWidget);

      await tester.tap(find.byKey(const Key('provider_chip_doubao')));
      await _pumpTransition(tester, 300);
      expect(find.text('豆包实时语音 App ID (X-Api-App-ID)'), findsOneWidget);

      // Switch back to Google and save a real key
      await tester.tap(find.byKey(const Key('provider_chip_google')));
      await _pumpTransition(tester, 300);
      await tester.enterText(
        find.byKey(const Key('settings_primary_api_key_field')),
        'AIzaTestKey123',
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
      await _pumpTransition(tester, 300);
      await tester.tap(
        find.byKey(const Key('settings_separate_note_provider_switch')),
      );
      await _flushRealAsync(tester, 80);
      await _pumpTransition(tester, 300);
      await tester.drag(find.byType(ListView).first, const Offset(0, -180));
      await _pumpTransition(tester, 200);
      expect(
        find.byKey(const Key('note_provider_chip_custom_openai')),
        findsOneWidget,
      );
      // Toggle back off so notes share Google API key
      await tester.tap(
        find.byKey(const Key('settings_separate_note_provider_switch')),
      );
      await _flushRealAsync(tester, 80);
      await _pumpTransition(tester, 250);

      await tester.drag(find.byType(ListView).first, const Offset(0, -240));
      await _pumpTransition(tester, 250);
      await tester.tap(find.byKey(const Key('settings_save_keys_btn')));
      await _flushRealAsync(tester, 100);
      await _pumpTransition(tester, 300);

      // 5. Return to Stage, dismiss save SnackBar, place call, send text, and hang up
      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('settings_save_keys_btn'))),
      ).clearSnackBars();
      await tester.tap(find.byTooltip('Back'));
      await _pumpTransition(tester);
      await tester.tap(find.byKey(const Key('stage_call_btn')));
      // Allow multi-step async DB + channel setup + mock connect to settle.
      for (var i = 0; i < 6; i++) {
        await _flushRealAsync(tester, 60);
        await tester.pump(const Duration(milliseconds: 50));
      }
      final stageEl = tester.element(find.byKey(const Key('stage_call_btn')));
      final container = ProviderScope.containerOf(stageEl);
      final debugSettings = container.read(settingsControllerProvider);
      final debugStage = container.read(stageControllerProvider);
      expect(
        find.byIcon(Icons.call_end_rounded),
        findsOneWidget,
        reason:
            'provider=${debugSettings.activeProvider}, '
            'conn=${debugStage.connectionState}, '
            'notice=${debugStage.activeNotice?.title}/${debugStage.activeNotice?.subtitle}',
      );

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
      await _pumpTransition(tester);
      await tester.tap(find.byKey(const Key('stage_call_btn')));
      await _flushRealAsync(tester, 100);
      await _pumpTransition(tester, 250);

      // 6. Generate daily note via shared Google LLM key & verify cache hit toast
      await tester.tap(find.byKey(const Key('stage_notes_btn')));
      await _flushRealAsync(tester, 100);
      await _pumpTransition(tester);
      await tester.tap(find.byKey(const Key('notes_generate_today_btn')));
      await _flushRealAsync(tester, 150);
      await _pumpTransition(tester, 400);
      expect(find.textContaining('今日复盘信'), findsAtLeastNWidgets(1));
      expect(find.textContaining('70%'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(memoryDb.close);
    },
  );
}
