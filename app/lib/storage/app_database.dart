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

/// Persistent plugin enable/disable & config states (`PLUGIN_STATES` table).
class PluginStates extends Table {
  TextColumn get pluginId => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  TextColumn get configJson => text().withDefault(const Constant('{}'))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {pluginId};
}

/// Versioned snapshots of the virtual pet's persona document (`PET_SOUL.md`).
class PetSoulRevisions extends Table {
  TextColumn get id => text()();
  TextColumn get markdownContent => text()();
  TextColumn get changeNote => text().withDefault(const Constant(''))();
  TextColumn get updatedBy =>
      text().withDefault(const Constant('system'))(); // user | agent | system
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Mem0-inspired structured user facts & evolving preferences with conflict history.
class UserFacts extends Table {
  TextColumn get id => text()();
  TextColumn get category =>
      text()(); // preference|profile|relationship|habit|taboo|open_loop
  TextColumn get factKey => text()();
  TextColumn get factValue => text()();
  RealColumn get confidence => real().withDefault(const Constant(0.85))();
  TextColumn get status => text().withDefault(
    const Constant('active'),
  )(); // active|superseded|deleted
  TextColumn get supersededBy => text().nullable()();
  TextColumn get sourceConversationId => text().nullable()();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Summarized episodic conversation memories indexed for SQLite FTS5 + Float32 Vector RRF.
class EpisodicMemories extends Table {
  TextColumn get id => text()();
  TextColumn get conversationId => text().nullable()();
  TextColumn get dateKey => text()();
  TextColumn get summary => text()();
  TextColumn get keywords => text().withDefault(const Constant(''))();
  TextColumn get entities => text().withDefault(const Constant(''))();
  TextColumn get emotionTag => text().withDefault(const Constant(''))();
  BlobColumn get embeddingBytes => blob().nullable()();
  IntColumn get embeddingDim => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Rich multimodal moments (camera snapshots, quotes, mood stamps) captured for Scrapbook.
class ScrapbookMoments extends Table {
  TextColumn get id => text()();
  TextColumn get dateKey => text()();
  TextColumn get caption => text()();
  TextColumn get quote => text().withDefault(const Constant(''))();
  TextColumn get moodTag => text().withDefault(const Constant('微光时刻'))();
  TextColumn get imagePath => text().nullable()();
  TextColumn get imageBase64Thumb => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Daily user physical/emotional battery logs (1..5) for Energy-Aware Schedule plugin.
class EnergyLogs extends Table {
  TextColumn get id => text()();
  TextColumn get dateKey => text()();
  IntColumn get level => integer()(); // 1..5
  TextColumn get moodNote => text().withDefault(const Constant(''))();
  DateTimeColumn get recordedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Flexible energy-tagged schedule blocks with optional native system calendar sync ID.
class ScheduleBlocks extends Table {
  TextColumn get id => text()();
  TextColumn get dateKey => text()();
  TextColumn get title => text()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get startAt => dateTime().nullable()();
  IntColumn get durationMin => integer().withDefault(const Constant(30))();
  TextColumn get energyCost =>
      text().withDefault(const Constant('medium'))(); // low | medium | high
  TextColumn get flexibility => text().withDefault(
    const Constant('flexible'),
  )(); // fixed | flexible | optional
  TextColumn get status => text().withDefault(
    const Constant('pending'),
  )(); // pending | proposed | completed | deferred
  TextColumn get externalCalendarEventId => text().nullable()();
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
    this.userFactCount = 0,
    this.episodicMemoryCount = 0,
    this.scrapbookMomentCount = 0,
    this.scheduleBlockCount = 0,
  });

  final int conversationCount;
  final int messageCount;
  final int noteCount;
  final int customStyleCount;
  final int userFactCount;
  final int episodicMemoryCount;
  final int scrapbookMomentCount;
  final int scheduleBlockCount;
}

class FtsMemoryHit {
  const FtsMemoryHit({required this.memoryId, required this.rankScore});

  final String memoryId;
  final double rankScore;
}

@DriftDatabase(
  tables: [
    Conversations,
    Messages,
    NoteStyles,
    DailyNotes,
    PluginStates,
    PetSoulRevisions,
    UserFacts,
    EpisodicMemories,
    ScrapbookMoments,
    EnergyLogs,
    ScheduleBlocks,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? _openDefaultConnection());

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(name: 'omni_nook_db');
  }

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _ensureFtsTables();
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
      if (from < 3) {
        await m.createTable(pluginStates);
        await m.createTable(petSoulRevisions);
        await m.createTable(userFacts);
        await m.createTable(episodicMemories);
        await m.createTable(scrapbookMoments);
        await m.createTable(energyLogs);
        await m.createTable(scheduleBlocks);
      }
      await _ensureFtsTables();
      await seedBuiltinNoteStyles();
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await _ensureFtsTables();
      await seedBuiltinNoteStyles();
    },
  );

  Future<void> _ensureFtsTables() async {
    try {
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS episodic_memories_fts '
        'USING fts5(memory_id UNINDEXED, searchable_text, tokenize=\'unicode61\')',
      );
    } catch (_) {
      // Fallback gracefully if an embedded SQLite build omits FTS5.
    }
  }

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

  // ── Plugin States ──────────────────────────────────────────────────────────

  Stream<List<PluginState>> watchPluginStates() {
    return select(pluginStates).watch();
  }

  Future<List<PluginState>> getAllPluginStates() {
    return select(pluginStates).get();
  }

  Future<PluginState?> getPluginState(String pluginId) {
    return (select(
      pluginStates,
    )..where((p) => p.pluginId.equals(pluginId))).getSingleOrNull();
  }

  Future<void> upsertPluginState({
    required String pluginId,
    required bool enabled,
    String? configJson,
  }) async {
    final existing = await getPluginState(pluginId);
    await into(pluginStates).insertOnConflictUpdate(
      PluginStatesCompanion.insert(
        pluginId: pluginId,
        enabled: Value(enabled),
        configJson: Value(configJson ?? existing?.configJson ?? '{}'),
        updatedAt: DateTime.now(),
      ),
    );
  }

  // ── Pet Soul Revisions (`PET_SOUL.md`) ─────────────────────────────────────

  Future<PetSoulRevision?> getLatestPetSoul() {
    return (select(petSoulRevisions)
          ..orderBy([(r) => OrderingTerm.desc(r.createdAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Stream<PetSoulRevision?> watchLatestPetSoul() {
    return (select(petSoulRevisions)
          ..orderBy([(r) => OrderingTerm.desc(r.createdAt)])
          ..limit(1))
        .watchSingleOrNull();
  }

  Future<List<PetSoulRevision>> getPetSoulHistory({int limit = 15}) {
    return (select(petSoulRevisions)
          ..orderBy([(r) => OrderingTerm.desc(r.createdAt)])
          ..limit(limit))
        .get();
  }

  Future<void> insertPetSoulRevision({
    required String id,
    required String markdownContent,
    required String changeNote,
    required String updatedBy,
    DateTime? createdAt,
  }) async {
    await into(petSoulRevisions).insertOnConflictUpdate(
      PetSoulRevisionsCompanion.insert(
        id: id,
        markdownContent: markdownContent,
        changeNote: Value(changeNote),
        updatedBy: Value(updatedBy),
        createdAt: createdAt ?? DateTime.now(),
      ),
    );
  }

  // ── User Facts & Preference Evolution ──────────────────────────────────────

  Stream<List<UserFact>> watchActiveUserFacts({String? category}) {
    final query = select(userFacts)
      ..where((f) => f.status.equals('active'))
      ..orderBy([
        (f) => OrderingTerm.desc(f.pinned),
        (f) => OrderingTerm.desc(f.updatedAt),
      ]);
    if (category != null && category.isNotEmpty) {
      query.where((f) => f.category.equals(category));
    }
    return query.watch();
  }

  Future<List<UserFact>> getActiveUserFacts({
    String? category,
    int limit = 50,
  }) {
    final query = select(userFacts)
      ..where((f) => f.status.equals('active'))
      ..orderBy([
        (f) => OrderingTerm.desc(f.pinned),
        (f) => OrderingTerm.desc(f.updatedAt),
      ])
      ..limit(limit);
    if (category != null && category.isNotEmpty) {
      query.where((f) => f.category.equals(category));
    }
    return query.get();
  }

  Future<List<UserFact>> getUserFactHistory(String factKey) {
    return (select(userFacts)
          ..where((f) => f.factKey.equals(factKey))
          ..orderBy([(f) => OrderingTerm.desc(f.updatedAt)]))
        .get();
  }

  /// Mem0-style conflict-resolving upsert: if an active fact with the same
  /// normalized [factKey] exists and differs in value, marks the old fact as
  /// `superseded` pointing to the new [id].
  Future<({UserFact saved, UserFact? superseded})> upsertUserFactWithConflict({
    required String id,
    required String category,
    required String factKey,
    required String factValue,
    double confidence = 0.85,
    String? sourceConversationId,
    bool? pinned,
    DateTime? now,
  }) async {
    final normalizedKey = factKey.trim().toLowerCase();
    final trimmedValue = factValue.trim();
    final timestamp = now ?? DateTime.now();

    final existing =
        await (select(userFacts)
              ..where(
                (f) =>
                    f.factKey.equals(normalizedKey) & f.status.equals('active'),
              )
              ..orderBy([(f) => OrderingTerm.desc(f.updatedAt)])
              ..limit(1))
            .getSingleOrNull();

    if (existing != null && existing.factValue.trim() == trimmedValue) {
      await (update(userFacts)..where((f) => f.id.equals(existing.id))).write(
        UserFactsCompanion(
          category: Value(category),
          confidence: Value(confidence),
          pinned: Value(pinned ?? existing.pinned),
          updatedAt: Value(timestamp),
        ),
      );
      final refreshed = await (select(
        userFacts,
      )..where((f) => f.id.equals(existing.id))).getSingle();
      return (saved: refreshed, superseded: null);
    }

    return transaction(() async {
      if (existing != null) {
        await (update(userFacts)..where((f) => f.id.equals(existing.id))).write(
          UserFactsCompanion(
            status: const Value('superseded'),
            supersededBy: Value(id),
            updatedAt: Value(timestamp),
          ),
        );
      }

      await into(userFacts).insertOnConflictUpdate(
        UserFactsCompanion.insert(
          id: id,
          category: category,
          factKey: normalizedKey,
          factValue: trimmedValue,
          confidence: Value(confidence),
          status: const Value('active'),
          sourceConversationId: Value(sourceConversationId),
          pinned: Value(pinned ?? existing?.pinned ?? false),
          updatedAt: timestamp,
        ),
      );

      final inserted = await (select(
        userFacts,
      )..where((f) => f.id.equals(id))).getSingle();
      return (saved: inserted, superseded: existing);
    });
  }

  Future<void> setUserFactPinned(String id, bool pinned) async {
    await (update(userFacts)..where((f) => f.id.equals(id))).write(
      UserFactsCompanion(
        pinned: Value(pinned),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> softDeleteUserFact(String id) async {
    await (update(userFacts)..where((f) => f.id.equals(id))).write(
      UserFactsCompanion(
        status: const Value('deleted'),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // ── Episodic Memories & SQLite FTS5 Hybrid Index ───────────────────────────

  Future<void> insertEpisodicMemory({
    required String id,
    String? conversationId,
    required String dateKey,
    required String summary,
    required String keywords,
    required String entities,
    required String emotionTag,
    required String tokenizedSearchText,
    Uint8List? embeddingBytes,
    int embeddingDim = 0,
    DateTime? createdAt,
  }) async {
    await transaction(() async {
      await into(episodicMemories).insertOnConflictUpdate(
        EpisodicMemoriesCompanion.insert(
          id: id,
          conversationId: Value(conversationId),
          dateKey: dateKey,
          summary: summary,
          keywords: Value(keywords),
          entities: Value(entities),
          emotionTag: Value(emotionTag),
          embeddingBytes: Value(embeddingBytes),
          embeddingDim: Value(embeddingDim),
          createdAt: createdAt ?? DateTime.now(),
        ),
      );
      try {
        await customStatement(
          'DELETE FROM episodic_memories_fts WHERE memory_id = ?',
          <Object?>[id],
        );
        await customStatement(
          'INSERT INTO episodic_memories_fts(memory_id, searchable_text) VALUES (?, ?)',
          <Object?>[id, tokenizedSearchText],
        );
      } catch (_) {
        // Ignore if FTS5 is unavailable in a custom SQLite runtime.
      }
    });
  }

  Stream<List<EpisodicMemory>> watchRecentEpisodicMemories({int limit = 40}) {
    return (select(episodicMemories)
          ..orderBy([(e) => OrderingTerm.desc(e.createdAt)])
          ..limit(limit))
        .watch();
  }

  Future<List<EpisodicMemory>> getAllEpisodicMemories({int limit = 2000}) {
    return (select(episodicMemories)
          ..orderBy([(e) => OrderingTerm.desc(e.createdAt)])
          ..limit(limit))
        .get();
  }

  Future<List<EpisodicMemory>> getEpisodicMemoriesByIds(List<String> ids) {
    if (ids.isEmpty) return Future<List<EpisodicMemory>>.value(const []);
    return (select(episodicMemories)..where((e) => e.id.isIn(ids))).get();
  }

  Future<List<FtsMemoryHit>> searchEpisodicMemoriesFts(
    String ftsMatchQuery, {
    int limit = 20,
  }) async {
    final q = ftsMatchQuery.trim();
    if (q.isEmpty) return const <FtsMemoryHit>[];
    try {
      final rows = await customSelect(
        'SELECT memory_id, bm25(episodic_memories_fts) AS score '
        'FROM episodic_memories_fts '
        'WHERE episodic_memories_fts MATCH ? '
        'ORDER BY score ASC LIMIT ?',
        variables: <Variable<Object>>[
          Variable.withString(q),
          Variable.withInt(limit),
        ],
      ).get();
      return rows
          .map(
            (QueryRow r) => FtsMemoryHit(
              memoryId: r.read<String>('memory_id'),
              // SQLite bm25() returns more negative values for stronger hits.
              rankScore: -(r.read<double>('score')),
            ),
          )
          .toList();
    } catch (_) {
      return const <FtsMemoryHit>[];
    }
  }

  Future<void> deleteEpisodicMemory(String id) async {
    await transaction(() async {
      await (delete(episodicMemories)..where((e) => e.id.equals(id))).go();
      try {
        await customStatement(
          'DELETE FROM episodic_memories_fts WHERE memory_id = ?',
          <Object?>[id],
        );
      } catch (_) {
        // Ignore if FTS5 table is unavailable.
      }
    });
  }

  // ── Scrapbook Moments ──────────────────────────────────────────────────────

  Future<void> insertScrapbookMoment({
    required String id,
    required String dateKey,
    required String caption,
    String quote = '',
    String moodTag = '微光时刻',
    String? imagePath,
    String? imageBase64Thumb,
    DateTime? createdAt,
  }) async {
    await into(scrapbookMoments).insertOnConflictUpdate(
      ScrapbookMomentsCompanion.insert(
        id: id,
        dateKey: dateKey,
        caption: caption,
        quote: Value(quote),
        moodTag: Value(moodTag),
        imagePath: Value(imagePath),
        imageBase64Thumb: Value(imageBase64Thumb),
        createdAt: createdAt ?? DateTime.now(),
      ),
    );
  }

  Stream<List<ScrapbookMoment>> watchScrapbookMomentsForDate(String dateKey) {
    return (select(scrapbookMoments)
          ..where((m) => m.dateKey.equals(dateKey))
          ..orderBy([(m) => OrderingTerm.desc(m.createdAt)]))
        .watch();
  }

  Future<List<ScrapbookMoment>> getScrapbookMomentsForDate(String dateKey) {
    return (select(scrapbookMoments)
          ..where((m) => m.dateKey.equals(dateKey))
          ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
        .get();
  }

  Future<void> deleteScrapbookMoment(String id) async {
    await (delete(scrapbookMoments)..where((m) => m.id.equals(id))).go();
  }

  // ── Energy Logs & Schedule Blocks ──────────────────────────────────────────

  Future<void> insertEnergyLog({
    required String id,
    required String dateKey,
    required int level,
    String moodNote = '',
    DateTime? recordedAt,
  }) async {
    await into(energyLogs).insertOnConflictUpdate(
      EnergyLogsCompanion.insert(
        id: id,
        dateKey: dateKey,
        level: level.clamp(1, 5),
        moodNote: Value(moodNote),
        recordedAt: recordedAt ?? DateTime.now(),
      ),
    );
  }

  Stream<EnergyLog?> watchLatestEnergyLogForDate(String dateKey) {
    return (select(energyLogs)
          ..where((e) => e.dateKey.equals(dateKey))
          ..orderBy([(e) => OrderingTerm.desc(e.recordedAt)])
          ..limit(1))
        .watchSingleOrNull();
  }

  Future<EnergyLog?> getLatestEnergyLogForDate(String dateKey) {
    return (select(energyLogs)
          ..where((e) => e.dateKey.equals(dateKey))
          ..orderBy([(e) => OrderingTerm.desc(e.recordedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> upsertScheduleBlock({
    required String id,
    required String dateKey,
    required String title,
    String notes = '',
    DateTime? startAt,
    int durationMin = 30,
    String energyCost = 'medium',
    String flexibility = 'flexible',
    String status = 'pending',
    String? externalCalendarEventId,
    DateTime? updatedAt,
  }) async {
    await into(scheduleBlocks).insertOnConflictUpdate(
      ScheduleBlocksCompanion.insert(
        id: id,
        dateKey: dateKey,
        title: title,
        notes: Value(notes),
        startAt: Value(startAt),
        durationMin: Value(durationMin),
        energyCost: Value(energyCost),
        flexibility: Value(flexibility),
        status: Value(status),
        externalCalendarEventId: Value(externalCalendarEventId),
        updatedAt: updatedAt ?? DateTime.now(),
      ),
    );
  }

  Stream<List<ScheduleBlock>> watchScheduleBlocksForDate(String dateKey) {
    return (select(scheduleBlocks)
          ..where((s) => s.dateKey.equals(dateKey))
          ..orderBy([
            (s) => OrderingTerm.asc(s.startAt),
            (s) => OrderingTerm.desc(s.updatedAt),
          ]))
        .watch();
  }

  Future<List<ScheduleBlock>> getScheduleBlocksForDate(String dateKey) {
    return (select(scheduleBlocks)
          ..where((s) => s.dateKey.equals(dateKey))
          ..orderBy([
            (s) => OrderingTerm.asc(s.startAt),
            (s) => OrderingTerm.desc(s.updatedAt),
          ]))
        .get();
  }

  Future<void> updateScheduleBlockStatus({
    required String id,
    required String status,
    String? dateKey,
    String? externalCalendarEventId,
  }) async {
    await (update(scheduleBlocks)..where((s) => s.id.equals(id))).write(
      ScheduleBlocksCompanion(
        status: Value(status),
        dateKey: dateKey != null ? Value(dateKey) : const Value.absent(),
        externalCalendarEventId: externalCalendarEventId != null
            ? Value(externalCalendarEventId)
            : const Value.absent(),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteScheduleBlock(String id) async {
    await (delete(scheduleBlocks)..where((s) => s.id.equals(id))).go();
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
    final factCount =
        await (selectOnly(userFacts)
              ..where(userFacts.status.equals('active'))
              ..addColumns([userFacts.id.count()]))
            .map((row) => row.read(userFacts.id.count()) ?? 0)
            .getSingle();
    final epCount =
        await (selectOnly(episodicMemories)
              ..addColumns([episodicMemories.id.count()]))
            .map((row) => row.read(episodicMemories.id.count()) ?? 0)
            .getSingle();
    final momentCount =
        await (selectOnly(scrapbookMoments)
              ..addColumns([scrapbookMoments.id.count()]))
            .map((row) => row.read(scrapbookMoments.id.count()) ?? 0)
            .getSingle();
    final schedCount =
        await (selectOnly(scheduleBlocks)
              ..addColumns([scheduleBlocks.id.count()]))
            .map((row) => row.read(scheduleBlocks.id.count()) ?? 0)
            .getSingle();
    return StorageStats(
      conversationCount: convCount,
      messageCount: msgCount,
      noteCount: noteCount,
      customStyleCount: customStyleCount,
      userFactCount: factCount,
      episodicMemoryCount: epCount,
      scrapbookMomentCount: momentCount,
      scheduleBlockCount: schedCount,
    );
  }

  Future<void> clearAllUserData() async {
    await transaction(() async {
      await delete(messages).go();
      await delete(conversations).go();
      await delete(dailyNotes).go();
      await delete(userFacts).go();
      await delete(episodicMemories).go();
      await delete(scrapbookMoments).go();
      await delete(energyLogs).go();
      await delete(scheduleBlocks).go();
      await delete(petSoulRevisions).go();
      await (delete(noteStyles)..where((s) => s.isBuiltin.equals(false))).go();
      try {
        await customStatement('DELETE FROM episodic_memories_fts');
      } catch (_) {
        // Ignore if FTS5 table is unavailable.
      }
    });
  }
}
