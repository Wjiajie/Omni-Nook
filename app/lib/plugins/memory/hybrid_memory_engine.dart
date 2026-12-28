import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../storage/app_database.dart';

typedef TextEmbedder = Future<List<double>?> Function(String text);

@immutable
class HybridMemoryMatch {
  const HybridMemoryMatch({
    required this.id,
    required this.kind, // 'fact' | 'episode'
    required this.title,
    required this.content,
    required this.rrfScore,
    required this.matchedByFts,
    required this.matchedByVector,
    this.dateKey,
    this.category,
  });

  final String id;
  final String kind;
  final String title;
  final String content;
  final double rrfScore;
  final bool matchedByFts;
  final bool matchedByVector;
  final String? dateKey;
  final String? category;
}

/// Local single-file Hybrid RAG engine (Plan M1-a):
/// - SQLite FTS5 BM25 keyword retrieval with CJK bigram+unigram tokenization
/// - Exact L2-normalized Float32 vector cosine scan (in Dart Isolate for large stores)
/// - Reciprocal Rank Fusion (RRF, k = 60) merging keyword + semantic rankings
/// - Mem0-style structured user fact conflict resolution (`ADD / UPDATE / SUPERSEDE`)
class HybridMemoryEngine {
  HybridMemoryEngine({required AppDatabase database, this.embedder})
    : _db = database;

  final AppDatabase _db;
  final TextEmbedder? embedder;
  final Uuid _uuid = const Uuid();

  static const int _rrfK = 60;

  /// Tokenizes CJK + Latin text into space-delimited terms (words + CJK bigrams
  /// + CJK unigrams) so SQLite's built-in `unicode61` FTS5 tokenizer delivers
  /// accurate Chinese & English BM25 matching with zero native CJK plugin deps.
  static String tokenizeForFtsIndex(String rawText) {
    final normalized = rawText.toLowerCase().trim();
    if (normalized.isEmpty) return '';

    final tokens = <String>[];
    final wordMatches = RegExp(r'[a-z0-9_]+').allMatches(normalized);
    for (final m in wordMatches) {
      final w = m.group(0);
      if (w != null && w.isNotEmpty) tokens.add(w);
    }

    // Extract contiguous CJK runs -> unigrams + bigrams for high recall & precision
    final cjkRuns = RegExp(r'[\u4e00-\u9fff]+').allMatches(normalized);
    for (final match in cjkRuns) {
      final run = match.group(0)!;
      if (run.length <= 8) {
        tokens.add(run);
      }
      for (var i = 0; i < run.length; i++) {
        tokens.add(run[i]);
        if (i + 1 < run.length) {
          tokens.add(run.substring(i, i + 2));
        }
      }
    }
    return tokens.join(' ');
  }

  /// Builds an FTS5 `OR` match query from user input while escaping syntax chars.
  static String buildFtsMatchQuery(String rawQuery) {
    final normalized = rawQuery.toLowerCase().trim();
    if (normalized.isEmpty) return '';
    final terms = <String>{};

    for (final m in RegExp(r'[a-z0-9_]+').allMatches(normalized)) {
      final w = m.group(0);
      if (w != null && w.length >= 2) terms.add('"$w"');
    }

    for (final m in RegExp(r'[\u4e00-\u9fff]+').allMatches(normalized)) {
      final run = m.group(0)!;
      if (run.length == 1) {
        terms.add('"$run"');
      } else {
        for (var i = 0; i + 1 < run.length; i++) {
          terms.add('"${run.substring(i, i + 2)}"');
        }
        if (run.length <= 4) {
          terms.add('"$run"');
        }
      }
    }
    if (terms.isEmpty) return '';
    return terms.take(18).join(' OR ');
  }

  static Uint8List encodeFloat32Vector(List<double> values) {
    final list = Float32List(values.length);
    var sumSq = 0.0;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      sumSq += v * v;
    }
    final invNorm = sumSq > 1e-12 ? 1.0 / math.sqrt(sumSq) : 1.0;
    for (var i = 0; i < values.length; i++) {
      list[i] = values[i] * invNorm;
    }
    return list.buffer.asUint8List();
  }

  static Float32List decodeFloat32Vector(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length % 4 != 0) {
      return Float32List(0);
    }
    final copy = Uint8List.fromList(bytes);
    return copy.buffer.asFloat32List();
  }

  static double dotCosine(Float32List a, Float32List b) {
    if (a.isEmpty || a.length != b.length) return 0.0;
    var sum = 0.0;
    for (var i = 0; i < a.length; i++) {
      sum += a[i] * b[i];
    }
    return sum;
  }

  /// Stores a summarized episodic memory with FTS5 index & optional embedding.
  Future<String> recordEpisode({
    required String dateKey,
    required String summary,
    String keywords = '',
    String entities = '',
    String emotionTag = '',
    String? conversationId,
    TextEmbedder? embedderOverride,
  }) async {
    final id = _uuid.v4();
    final combined = '$summary $keywords $entities $emotionTag'.trim();
    final tokenized = tokenizeForFtsIndex(combined);

    Uint8List? vectorBytes;
    var vectorDim = 0;
    final fn = embedderOverride ?? embedder;
    if (fn != null) {
      try {
        final vec = await fn(combined);
        if (vec != null && vec.isNotEmpty) {
          vectorBytes = encodeFloat32Vector(vec);
          vectorDim = vec.length;
        }
      } catch (_) {
        // Gracefully persist without embedding; FTS5 remains fully operational.
      }
    }

    await _db.insertEpisodicMemory(
      id: id,
      conversationId: conversationId,
      dateKey: dateKey,
      summary: summary.trim(),
      keywords: keywords.trim(),
      entities: entities.trim(),
      emotionTag: emotionTag.trim(),
      tokenizedSearchText: tokenized,
      embeddingBytes: vectorBytes,
      embeddingDim: vectorDim,
    );
    return id;
  }

  /// Upserts a user preference/fact with Mem0-style conflict resolution
  /// (supersedes stale conflicting value on the same normalized key).
  Future<({UserFact saved, UserFact? superseded})> upsertPreference({
    required String category,
    required String factKey,
    required String factValue,
    double confidence = 0.88,
    String? sourceConversationId,
    bool? pinned,
  }) {
    return _db.upsertUserFactWithConflict(
      id: _uuid.v4(),
      category: category,
      factKey: factKey,
      factValue: factValue,
      confidence: confidence,
      sourceConversationId: sourceConversationId,
      pinned: pinned,
    );
  }

  /// Runs Hybrid Retrieval (SQLite FTS5 BM25 + Float32 Vector Cosine -> RRF)
  /// across both episodic memories and active user facts.
  Future<List<HybridMemoryMatch>> searchHybrid(
    String query, {
    int limit = 6,
    TextEmbedder? embedderOverride,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <HybridMemoryMatch>[];

    // 1. Sparse keyword retrieval via SQLite FTS5 BM25
    final ftsQuery = buildFtsMatchQuery(trimmed);
    final ftsHits = await _db.searchEpisodicMemoriesFts(
      ftsQuery,
      limit: limit * 3,
    );
    final ftsRankById = <String, int>{};
    for (var i = 0; i < ftsHits.length; i++) {
      ftsRankById[ftsHits[i].memoryId] = i + 1;
    }

    // 2. Dense semantic vector retrieval (exact Float32 cosine in Isolate when >= 128)
    final vecRankById = <String, int>{};
    final allEpisodes = await _db.getAllEpisodicMemories(limit: 2000);
    final episodeById = <String, EpisodicMemory>{
      for (final e in allEpisodes) e.id: e,
    };

    final fn = embedderOverride ?? embedder;
    List<double>? queryVec;
    if (fn != null) {
      try {
        queryVec = await fn(trimmed);
      } catch (_) {
        queryVec = null;
      }
    }

    if (queryVec != null && queryVec.isNotEmpty) {
      final qBytes = encodeFloat32Vector(queryVec);
      final candidates = <(String, Uint8List)>[
        for (final ep in allEpisodes)
          if (ep.embeddingBytes != null && ep.embeddingDim == queryVec.length)
            (ep.id, ep.embeddingBytes!),
      ];
      if (candidates.isNotEmpty) {
        final rankedVecIds = candidates.length >= 128
            ? await Isolate.run(
                () => _rankVectorsSync(qBytes, candidates, limit * 3),
              )
            : _rankVectorsSync(qBytes, candidates, limit * 3);
        for (var i = 0; i < rankedVecIds.length; i++) {
          vecRankById[rankedVecIds[i]] = i + 1;
        }
      }
    }

    // 3. Reciprocal Rank Fusion (RRF) across episodic candidates
    final candidateIds = <String>{...ftsRankById.keys, ...vecRankById.keys};
    final matches = <HybridMemoryMatch>[];
    for (final id in candidateIds) {
      final ep = episodeById[id];
      if (ep == null) continue;
      final ftsRank = ftsRankById[id];
      final vecRank = vecRankById[id];
      var score = 0.0;
      if (ftsRank != null) score += 1.0 / (_rrfK + ftsRank);
      if (vecRank != null) score += 1.15 / (_rrfK + vecRank);
      matches.add(
        HybridMemoryMatch(
          id: ep.id,
          kind: 'episode',
          title:
              '${ep.dateKey}${ep.emotionTag.isNotEmpty ? " · ${ep.emotionTag}" : ""}',
          content: ep.summary,
          rrfScore: score,
          matchedByFts: ftsRank != null,
          matchedByVector: vecRank != null,
          dateKey: ep.dateKey,
        ),
      );
    }

    // 4. Direct keyword match against structured active UserFacts
    final activeFacts = await _db.getActiveUserFacts(limit: 80);
    final qTokens = tokenizeForFtsIndex(trimmed)
        .split(' ')
        .where((String t) => t.length >= 2)
        .toSet();
    for (final fact in activeFacts) {
      final haystack = '${fact.factKey} ${fact.factValue} ${fact.category}'
          .toLowerCase();
      var overlap = 0;
      for (final tok in qTokens) {
        if (haystack.contains(tok)) overlap += 1;
      }
      if (overlap > 0 || haystack.contains(trimmed.toLowerCase())) {
        final boost = (fact.pinned ? 0.012 : 0.0) + overlap * 0.006;
        matches.add(
          HybridMemoryMatch(
            id: fact.id,
            kind: 'fact',
            title: '${fact.category} · ${fact.factKey}',
            content: fact.factValue,
            rrfScore: 1.0 / (_rrfK + 2) + boost,
            matchedByFts: true,
            matchedByVector: false,
            category: fact.category,
          ),
        );
      }
    }

    matches.sort((a, b) => b.rrfScore.compareTo(a.rrfScore));
    return matches.take(limit).toList(growable: false);
  }

  static List<String> _rankVectorsSync(
    Uint8List queryBytes,
    List<(String, Uint8List)> candidates,
    int topK,
  ) {
    final qVec = decodeFloat32Vector(queryBytes);
    final scored = <(String, double)>[];
    for (final (id, bytes) in candidates) {
      final sim = dotCosine(qVec, decodeFloat32Vector(bytes));
      if (sim > 0.15) {
        scored.add((id, sim));
      }
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(topK).map((e) => e.$1).toList(growable: false);
  }
}
