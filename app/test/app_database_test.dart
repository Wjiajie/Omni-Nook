import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:omni_nook/core/bus/agent_bus.dart';
import 'package:omni_nook/core/notes/daily_note_generator.dart';
import 'package:omni_nook/domain/models/app_settings.dart';
import 'package:omni_nook/domain/models/avatar_models.dart';
import 'package:omni_nook/duflex/camera_frame_sampler.dart';
import 'package:omni_nook/duflex/foreground_memory_assembler.dart';
import 'package:omni_nook/storage/app_database.dart';

void main() {
  group('AppDatabase & DailyNoteGenerator offline persistence', () {
    late AppDatabase db;
    late AgentBus bus;
    late DailyNoteGenerator generator;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      bus = AgentBus();
      generator = DailyNoteGenerator(database: db, agentBus: bus);
    });

    tearDown(() async {
      await bus.dispose();
      await db.close();
    });

    test(
      'seeds 3 builtin note styles and generates/searches/clears notes',
      () async {
        final styles = await db.getAllNoteStyles();
        expect(
          styles.map((s) => s.id),
          containsAll(<String>['warm_letter', 'bullet_journal', 'prose_diary']),
        );

        final today = DailyNoteGenerator.todayDateKey();
        await db.createConversation(
          id: 'conv-1',
          startedAt: DateTime.now(),
          avatarType: AvatarSkinType.pet.id,
          isDemo: true,
        );
        await db.insertMessage(
          id: 'msg-1',
          conversationId: 'conv-1',
          role: 'user',
          transcript: '今天完成了 Omni-Nook 初版架构联调',
          createdAt: DateTime.now(),
          hadCameraFrame: true,
        );

        final generated = await generator.generateForDate(
          dateKey: today,
          styleId: 'bullet_journal',
          avatarType: AvatarSkinType.pet,
          config: const ModelConnectionConfig(),
        );
        expect(generated.usedRemoteLlm, isFalse);
        expect(generated.contentMarkdown, contains('Omni-Nook 初版架构联调'));

        final matched = await db
            .watchAllDailyNotes(searchQuery: 'Omni-Nook')
            .first;
        expect(matched, hasLength(1));

        final assembler = ForegroundMemoryAssembler(database: db);
        final segments = await assembler.buildSystemSegments(
          activeAvatar: AvatarSkinType.pet,
          settings: const AppSettings(),
        );
        expect(segments.length, greaterThanOrEqualTo(2));

        final exported = await db.exportAllNotesAsMarkdown();
        expect(exported, contains(generated.title));

        await db.clearAllUserData();
        final stats = await db.getStorageStats();
        expect(stats.conversationCount, 0);
        expect(stats.messageCount, 0);
        expect(stats.noteCount, 0);
      },
    );
  });

  group('CameraFrameSampler DuFlex throttling & shader parity', () {
    test('throttles regular sampling to 1fps and allows high-detail burst', () {
      final sampler = CameraFrameSampler();
      final sampleImage = img.Image(width: 1200, height: 900);
      final pngBytes = Uint8List.fromList(img.encodePng(sampleImage));

      final t0 = DateTime(2026, 12, 27, 10, 0, 0);
      final first = sampler.compressAndTrack(pngBytes, now: t0);
      expect(first, isNotNull);

      // 300ms later should be throttled
      final throttled = sampler.compressAndTrack(
        pngBytes,
        now: t0.add(const Duration(milliseconds: 300)),
      );
      expect(throttled, isNull);

      // High-detail focus request overrides throttle
      sampler.requestHighDetailFrame();
      final burst = sampler.compressAndTrack(
        pngBytes,
        now: t0.add(const Duration(milliseconds: 400)),
      );
      expect(burst, isNotNull);
    });

    test('keeps app/shaders/aura_orb.frag synced with assets/shaders/aura_orb.frag', () {
      final appShader = File('shaders/aura_orb.frag');
      final sharedShader = File('../assets/shaders/aura_orb.frag');
      if (sharedShader.existsSync()) {
        expect(appShader.existsSync(), isTrue);
        expect(appShader.readAsStringSync(), sharedShader.readAsStringSync());
      }
    });
  });
}
