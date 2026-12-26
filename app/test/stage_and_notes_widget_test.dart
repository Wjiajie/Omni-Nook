import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omni_nook/app.dart';
import 'package:omni_nook/presentation/providers/app_providers.dart';
import 'package:omni_nook/storage/app_database.dart';
import 'package:omni_nook/storage/secure_config_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    'Voice-first Stage -> Avatar switch -> Demo call -> Drawer -> Daily notes -> Settings',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final memoryDb = AppDatabase(NativeDatabase.memory());
      final configStore = SecureConfigStore(secretVault: InMemorySecretVault());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(memoryDb),
            secureConfigStoreProvider.overrideWithValue(configStore),
          ],
          child: const OmniNookApp(),
        ),
      );
      await _flushRealAsync(tester);
      await _pumpTransition(tester, 150);

      // 1. Voice-first home launches directly to Stage with Aura avatar
      expect(
        find.byKey(const ValueKey<String>('avatar_skin_aura')),
        findsOneWidget,
      );
      expect(find.text('流动光晕'), findsOneWidget);

      // 2. Switch avatar to Cute Pet
      await tester.tap(find.byKey(const Key('stage_avatar_switch_btn')));
      await _pumpTransition(tester);
      expect(
        find.byKey(const ValueKey<String>('avatar_skin_pet')),
        findsOneWidget,
      );
      expect(find.text('可爱小动物'), findsOneWidget);

      // 3. Without API Key, tapping Call shows gentle guide bottom sheet
      await tester.tap(find.byKey(const Key('stage_call_btn')));
      await _pumpTransition(tester);
      expect(find.text('还未配置实时通话 API Key'), findsOneWidget);

      // 4. Start Demo mode call from the guide sheet
      await tester.tap(find.byKey(const Key('guide_start_demo_btn')));
      await _flushRealAsync(tester, 120);
      await _pumpTransition(tester, 400);
      await _flushRealAsync(tester, 120);
      await _pumpTransition(tester, 400);
      expect(find.textContaining('演示模式'), findsOneWidget);

      // 5. Open secondary transcript drawer and send a typed message
      await tester.tap(find.byKey(const Key('stage_drawer_handle')));
      await _pumpTransition(tester);
      await tester.enterText(
        find.byKey(const Key('drawer_text_input')),
        '今天工作计划推进很顺利',
      );
      await tester.tap(find.byKey(const Key('drawer_send_btn')));
      await _flushRealAsync(tester, 120);
      await _pumpTransition(tester, 600);
      expect(find.text('今天工作计划推进很顺利'), findsOneWidget);

      // Close drawer and hang up cleanly
      Navigator.of(tester.element(find.byKey(const Key('drawer_send_btn'))))
          .pop();
      await _pumpTransition(tester);
      await tester.tap(find.byKey(const Key('stage_call_btn')));
      await _flushRealAsync(tester, 120);
      await _pumpTransition(tester, 300);

      // 6. Navigate to Daily Notes page and generate today's note
      await tester.tap(find.byKey(const Key('stage_notes_btn')));
      await _flushRealAsync(tester, 100);
      await _pumpTransition(tester);
      expect(find.text('每日笔记'), findsOneWidget);

      await tester.tap(find.byKey(const Key('notes_generate_today_btn')));
      await _flushRealAsync(tester, 150);
      await _pumpTransition(tester, 500);
      expect(find.textContaining('给今天的你'), findsAtLeastNWidgets(1));
      expect(find.textContaining('今天工作计划推进很顺利'), findsAtLeastNWidgets(1));

      // 7. Switch style capsule to Bullet Journal
      await tester.tap(find.byKey(const Key('style_chip_bullet_journal')));
      await _flushRealAsync(tester, 150);
      await _pumpTransition(tester, 500);
      expect(find.textContaining('极简子弹笔记'), findsAtLeastNWidgets(2));

      // 8. Navigate back to Stage and open Settings page
      await tester.tap(find.byTooltip('Back'));
      await _pumpTransition(tester);
      await tester.tap(find.byKey(const Key('stage_settings_btn')));
      await _flushRealAsync(tester, 100);
      await _pumpTransition(tester);
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('伙伴定制'), findsOneWidget);

      // Unmount tree first so Drift watch streams close cleanly before closing memoryDb.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(memoryDb.close);
    },
  );
}
