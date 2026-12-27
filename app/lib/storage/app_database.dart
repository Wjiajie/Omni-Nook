import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Call / conversation sessions (`CONVERSATIONS` table in docs/02-architecture-plan.md).
class Conversations extends Table {
  TextColumn get id => text()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get avatarType => text().withDefault(const Constant('aura'))();
  IntColumn get durationSec => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Turn transcripts and events (`MESSAGES` table).
class Messages extends Table {
  TextColumn get id => text()();
  TextColumn get conversationId => text().references(Conversations, #id)();
  TextColumn get role => text()(); // user | assistant | system_event
  TextColumn get transcript => text()();
  BoolColumn get hadCameraFrame =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Builtin and user-defined daily note writing styles (`NOTE_STYLES` table).
class NoteStyles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get systemPrompt => text()();
  BoolColumn get isBuiltin => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Generated or user-edited daily conversation notes (`DAILY_NOTES` table).
class DailyNotes extends Table {
  TextColumn get id => text()();
  TextColumn get dateKey => text()(); // YYYY-MM-DD
  TextColumn get styleId => text().references(NoteStyles, #id)();
  TextColumn get avatarType => text().withDefault(const Constant('aura'))();
  TextColumn get title => text()();
  TextColumn get contentMarkdown => text()();
  TextColumn get summaryShort => text().withDefault(const Constant(''))();
  BoolColumn get isEditedByUser =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StorageStats {
  const StorageStats({
    required this.conversationCount,
    required this.messageCount,
    required this.noteCount,
    required this.customStyleCount,
  });

  final int conversationCount;
  final int messageCount;
  final int noteCount;
  final int customStyleCount;
}

@DriftDatabase(tables: [Conversations, Messages, NoteStyles, DailyNotes])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? _openDefaultConnection());

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(name: 'omni_nook_db');
  }

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await seedBuiltinNoteStyles();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        try {
          await customStatement(
            'ALTER TABLE conversations DROP COLUMN is_demo',
          );
        } catch (_) {
          // Ignore if running on an older SQLite build or column already removed.
        }
      }
      await seedBuiltinNoteStyles();
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await seedBuiltinNoteStyles();
    },
  );

  static const List<({String id, String name, String prompt})>
  builtinStyleSeeds = [
    (
      id: 'warm_letter',
      name: '温暖来信',
      prompt: '请以虚拟陪伴伙伴的第一人称温暖口吻给用户写一封当日来信。回顾今天聊到的心情与细节，给予真诚共情与轻柔鼓励，结构含亲切称呼、正文两到三段与落款，不使用生硬清单。',
    ),
    (
      id: 'bullet_journal',
      name: '极简子弹笔记',
      prompt: '请将当日对话提炼为清晰克制的子弹笔记（Markdown 格式）：包含「今日要点」「灵感与结论」「明日待办」三个简短小节，每条一句话，突出行动项与关键决定。',
    ),
    (
      id: 'prose_diary',
      name: '散文日记',
      prompt:
          '请以细腻克制的中文散文笔触写一篇当日日记，捕捉对话里的情绪流动、画面片段与思考余韵，像纸质手账一样自然舒展，字数 250~450 字。',
    ),
  ];

  Future<void> seedBuiltinNoteStyles() async {
    await batch((Batch b) {
      b.insertAllOnConflictUpdate(
        noteStyles,
        builtinStyleSeeds
            .map(
              (seed) => NoteStylesCompanion.insert(
                id: seed.id,
                name: seed.name,
                systemPrompt: seed.prompt,
                isBuiltin: const Value(true),
              ),
            )
            .toList(),
      );
    });
  }

  // ── Conversations & Messages ───────────────────────────────────────────────

  Future<void> createConversation({
    required String id,
    required DateTime startedAt,
    required String avatarType,
  }) async {
    await into(conversations).insertOnConflictUpdate(
      ConversationsCompanion.insert(
        id: id,
        startedAt: startedAt,
        avatarType: Value(avatarType),
      ),
    );
  }

  Future<void> finishConversation({
    required String id,
    required DateTime endedAt,
    required int durationSec,
  }) async {
    await (update(conversations)..where((c) => c.id.equals(id))).write(
      ConversationsCompanion(
        endedAt: Value(endedAt),
        durationSec: Value(durationSec),
      ),
    );
  }

  Future<void> insertMessage({
    required String id,
    required String conversationId,
    required String role,
    required String transcript,
    required DateTime createdAt,
    bool hadCameraFrame = false,
  }) async {
    await into(messages).insertOnConflictUpdate(
      MessagesCompanion.insert(
        id: id,
        conversationId: conversationId,
        role: role,
        transcript: transcript,
        hadCameraFrame: Value(hadCameraFrame),
        createdAt: createdAt,
      ),
    );
  }

  Future<List<Message>> getMessagesForDate(String dateKey) async {
    final parts = dateKey.split('-');
    if (parts.length != 3) {
      return const <Message>[];
    }
    final year = int.tryParse(parts[0]) ?? DateTime.now().year;
    final month = int.tryParse(parts[1]) ?? DateTime.now().month;
    final day = int.tryParse(parts[2]) ?? DateTime.now().day;
    final start = DateTime(year, month, day);
    final end = start.add(const Duration(days: 1));
    return (select(messages)
          ..where(
            (m) =>
                m.createdAt.isBiggerOrEqualValue(start) &
                m.createdAt.isSmallerThanValue(end),
          )
          ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
        .get();
  }

  Future<List<Message>> getRecentMessages({int limit = 40}) {
    return (select(messages)
          ..orderBy([(m) => OrderingTerm.desc(m.createdAt)])
          ..limit(limit))
        .get()
        .then((rows) => rows.reversed.toList());
  }

  // ── Note Styles ────────────────────────────────────────────────────────────

  Stream<List<NoteStyle>> watchNoteStyles() {
    return (select(noteStyles)..orderBy([
          (s) => OrderingTerm.desc(s.isBuiltin),
          (s) => OrderingTerm.asc(s.name),
        ]))
        .watch();
  }

  Future<List<NoteStyle>> getAllNoteStyles() {
    return (select(noteStyles)..orderBy([
          (s) => OrderingTerm.desc(s.isBuiltin),
          (s) => OrderingTerm.asc(s.name),
        ]))
        .get();
  }

  Future<NoteStyle?> getNoteStyleById(String id) {
    return (select(
      noteStyles,
    )..where((s) => s.id.equals(id))).getSingleOrNull();
  }

  Future<void> upsertCustomStyle({
    required String id,
    required String name,
    required String systemPrompt,
  }) async {
    await into(noteStyles).insertOnConflictUpdate(
      NoteStylesCompanion.insert(
        id: id,
        name: name,
        systemPrompt: systemPrompt,
        isBuiltin: const Value(false),
      ),
    );
  }

  Future<void> deleteCustomStyle(String id) async {
    await (delete(
      noteStyles,
    )..where((s) => s.id.equals(id) & s.isBuiltin.equals(false))).go();
  }

  // ── Daily Notes ────────────────────────────────────────────────────────────

  Stream<List<DailyNote>> watchAllDailyNotes({String searchQuery = ''}) {
    final normalized = searchQuery.trim();
    final query = select(dailyNotes)
      ..orderBy([
        (n) => OrderingTerm.desc(n.dateKey),
        (n) => OrderingTerm.desc(n.updatedAt),
      ]);
    if (normalized.isNotEmpty) {
      final pattern = '%$normalized%';
      query.where(
        (n) =>
            n.title.like(pattern) |
            n.contentMarkdown.like(pattern) |
            n.dateKey.like(pattern),
      );
    }
    return query.watch();
  }

  Future<List<DailyNote>> getRecentDailyNotes({int limit = 3}) {
    return (select(dailyNotes)
          ..orderBy([
            (n) => OrderingTerm.desc(n.dateKey),
            (n) => OrderingTerm.desc(n.updatedAt),
          ])
          ..limit(limit))
        .get();
  }

  Future<DailyNote?> getDailyNoteByDate(String dateKey) {
    return (select(dailyNotes)
          ..where((n) => n.dateKey.equals(dateKey))
          ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> upsertDailyNote({
    required String id,
    required String dateKey,
    required String styleId,
    required String avatarType,
    required String title,
    required String contentMarkdown,
    required String summaryShort,
    required bool isEditedByUser,
    required DateTime updatedAt,
  }) async {
    await into(dailyNotes).insertOnConflictUpdate(
      DailyNotesCompanion.insert(
        id: id,
        dateKey: dateKey,
        styleId: styleId,
        avatarType: Value(avatarType),
        title: title,
        contentMarkdown: contentMarkdown,
        summaryShort: Value(summaryShort),
        isEditedByUser: Value(isEditedByUser),
        updatedAt: updatedAt,
      ),
    );
  }

  Future<void> updateDailyNoteContent({
    required String id,
    required String title,
    required String contentMarkdown,
  }) async {
    final compact = contentMarkdown.replaceAll(RegExp(r'\s+'), ' ').trim();
    final shortSummary = compact.length > 120
        ? '${compact.substring(0, 120)}…'
        : compact;
    await (update(dailyNotes)..where((n) => n.id.equals(id))).write(
      DailyNotesCompanion(
        title: Value(title),
        contentMarkdown: Value(contentMarkdown),
        summaryShort: Value(shortSummary),
        isEditedByUser: const Value(true),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteDailyNote(String id) async {
    await (delete(dailyNotes)..where((n) => n.id.equals(id))).go();
  }

  Future<String> exportAllNotesAsMarkdown() async {
    final notes =
        await (select(dailyNotes)..orderBy([
              (n) => OrderingTerm.desc(n.dateKey),
              (n) => OrderingTerm.desc(n.updatedAt),
            ]))
            .get();
    final styles = await getAllNoteStyles();
    final styleNames = <String, String>{for (final s in styles) s.id: s.name};
    if (notes.isEmpty) {
      return '# Omni-Nook 每日笔记导出\n\n暂无已保存的每日笔记。\n';
    }
    final buffer = StringBuffer('# Omni-Nook 每日对话笔记导出\n\n');
    for (final note in notes) {
      final styleLabel = styleNames[note.styleId] ?? note.styleId;
      buffer
        ..writeln('---')
        ..writeln('## ${note.dateKey} · ${note.title}')
        ..writeln('> 文风：$styleLabel | 陪伴形象：${note.avatarType}')
        ..writeln()
        ..writeln(note.contentMarkdown.trim())
        ..writeln();
    }
    return buffer.toString();
  }

  Future<StorageStats> getStorageStats() async {
    final convCount =
        await (selectOnly(conversations)
              ..addColumns([conversations.id.count()]))
            .map((row) => row.read(conversations.id.count()) ?? 0)
            .getSingle();
    final msgCount =
        await (selectOnly(messages)..addColumns([messages.id.count()]))
            .map((row) => row.read(messages.id.count()) ?? 0)
            .getSingle();
    final noteCount =
        await (selectOnly(dailyNotes)..addColumns([dailyNotes.id.count()]))
            .map((row) => row.read(dailyNotes.id.count()) ?? 0)
            .getSingle();
    final customStyleCount =
        await (selectOnly(noteStyles)
              ..where(noteStyles.isBuiltin.equals(false))
              ..addColumns([noteStyles.id.count()]))
            .map((row) => row.read(noteStyles.id.count()) ?? 0)
            .getSingle();
    return StorageStats(
      conversationCount: convCount,
      messageCount: msgCount,
      noteCount: noteCount,
      customStyleCount: customStyleCount,
    );
  }

  Future<void> clearAllUserData() async {
    await transaction(() async {
      await delete(messages).go();
      await delete(conversations).go();
      await delete(dailyNotes).go();
      await (delete(noteStyles)..where((s) => s.isBuiltin.equals(false))).go();
    });
  }
}
