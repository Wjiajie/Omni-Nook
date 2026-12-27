import 'package:flutter/foundation.dart';

import '../../domain/models/provider_models.dart';

/// Structured prompt ordering engineered for maximum KV Prefix Cache hits
/// across Google Gemini, Doubao Volcengine Ark, and OpenAI-compatible APIs.
///
/// Order guarantee:
/// 1. [staticPrefix] — byte-identical invariant persona & rules (NO timestamps/UUIDs).
/// 2. [semiStaticContext] — append-only conversation transcript or recent note digests.
/// 3. [dynamicSuffix] — per-request instructions, date labels, style rewrite requests.
@immutable
class StructuredPromptPayload {
  const StructuredPromptPayload({
    required this.staticPrefix,
    this.semiStaticContext = '',
    this.dynamicSuffix = '',
  });

  final String staticPrefix;
  final String semiStaticContext;
  final String dynamicSuffix;

  /// Stable prefix shared across style rewrites / multi-turn calls of the same session.
  String get cacheablePrefix {
    final s = staticPrefix.trim();
    final c = semiStaticContext.trim();
    if (c.isEmpty) return s;
    return '$s\n\n$c';
  }

  /// Combines all non-empty segments in strict cache-friendly order.
  String toCombinedSystemInstructions() {
    final parts = <String>[
      staticPrefix.trim(),
      semiStaticContext.trim(),
      dynamicSuffix.trim(),
    ].where((String p) => p.isNotEmpty);
    return parts.join('\n\n');
  }
}

/// Token & cache-efficiency telemetry reported by providers.
@immutable
class CacheUsageMetrics {
  const CacheUsageMetrics({
    required this.providerLabel,
    required this.promptTokens,
    required this.cachedTokens,
    this.outputTokens = 0,
    this.explicitCacheReused = false,
  });

  final String providerLabel;
  final int promptTokens;
  final int cachedTokens;
  final int outputTokens;
  final bool explicitCacheReused;

  double get hitRate =>
      promptTokens > 0 ? (cachedTokens / promptTokens).clamp(0.0, 1.0) : 0.0;

  String get hitRatePercent => '${(hitRate * 100).round()}%';

  String toReadableSummary() {
    if (promptTokens <= 0) {
      return '$providerLabel · 已启用前缀稳定化缓存';
    }
    if (cachedTokens > 0) {
      final mode = explicitCacheReused ? '显式缓存命中' : '前缀缓存命中';
      return '$providerLabel · $mode $hitRatePercent ($cachedTokens/$promptTokens tokens)';
    }
    return '$providerLabel · 输入 $promptTokens tokens（本次建立前缀，后续请求将命中缓存）';
  }
}

@immutable
class CachedHandleEntry {
  const CachedHandleEntry({
    required this.providerId,
    required this.model,
    required this.fingerprint,
    required this.handleId,
    required this.expiresAt,
  });

  final AiProviderId providerId;
  final String model;
  final String fingerprint;
  final String handleId;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Strategy contract injected per provider into [PromptCacheOptimizer].
/// Adding a new provider only requires implementing this tiny adapter.
abstract interface class ProviderCacheStrategy {
  AiProviderId get providerId;

  /// Minimum estimated prefix token count before creating an explicit server cache handle.
  int get explicitCacheMinTokens;

  /// Builds optional realtime session config fields for caching/compression.
  Map<String, Object?> buildRealtimeCacheOptions({
    required bool enabled,
    String? resumptionHandle,
  });

  /// Parses usage metadata returned by the provider LLM/realtime API.
  CacheUsageMetrics? parseUsageMetrics(
    Map<String, Object?> rawJson, {
    bool explicitCacheReused = false,
  });
}

class GoogleGeminiCacheStrategy implements ProviderCacheStrategy {
  const GoogleGeminiCacheStrategy();

  @override
  AiProviderId get providerId => AiProviderId.google;

  @override
  int get explicitCacheMinTokens => 2048;

  @override
  Map<String, Object?> buildRealtimeCacheOptions({
    required bool enabled,
    String? resumptionHandle,
  }) {
    if (!enabled) {
      return <String, Object?>{
        if (resumptionHandle != null && resumptionHandle.isNotEmpty)
          'sessionResumption': <String, Object?>{'handle': resumptionHandle},
      };
    }
    return <String, Object?>{
      // Enables sliding window compression so Live sessions are not capped at 2m/15m
      // and keeps token usage bounded across long voice/vision conversations.
      'contextWindowCompression': <String, Object?>{
        'slidingWindow': <String, Object?>{},
      },
      'sessionResumption':
          resumptionHandle != null && resumptionHandle.isNotEmpty
          ? <String, Object?>{'handle': resumptionHandle}
          : <String, Object?>{},
    };
  }

  @override
  CacheUsageMetrics? parseUsageMetrics(
    Map<String, Object?> rawJson, {
    bool explicitCacheReused = false,
  }) {
    final usage = rawJson['usageMetadata'];
    if (usage is! Map) return null;
    final promptTokens = (usage['promptTokenCount'] as num?)?.toInt() ?? 0;
    final cachedTokens =
        (usage['cachedContentTokenCount'] as num?)?.toInt() ?? 0;
    final outputTokens =
        (usage['candidatesTokenCount'] as num?)?.toInt() ??
        (usage['responseTokenCount'] as num?)?.toInt() ??
        0;
    if (promptTokens == 0 && cachedTokens == 0 && outputTokens == 0) {
      return null;
    }
    return CacheUsageMetrics(
      providerLabel: 'Google Gemini',
      promptTokens: promptTokens,
      cachedTokens: cachedTokens,
      outputTokens: outputTokens,
      explicitCacheReused: explicitCacheReused,
    );
  }
}

class DoubaoArkCacheStrategy implements ProviderCacheStrategy {
  const DoubaoArkCacheStrategy();

  @override
  AiProviderId get providerId => AiProviderId.doubao;

  @override
  int get explicitCacheMinTokens => 1024;

  @override
  Map<String, Object?> buildRealtimeCacheOptions({
    required bool enabled,
    String? resumptionHandle,
  }) {
    // Volcengine realtime V3 maintains dialog context inside its session.
    return const <String, Object?>{};
  }

  /// Injects Volcengine Ark Responses API prefix caching options.
  Map<String, Object?> buildResponsesCachingBody({
    required bool enabled,
    String? previousResponseId,
  }) {
    if (!enabled) {
      return const <String, Object?>{};
    }
    if (previousResponseId != null && previousResponseId.isNotEmpty) {
      return <String, Object?>{'previous_response_id': previousResponseId};
    }
    return <String, Object?>{
      'store': true,
      'caching': <String, Object?>{'type': 'enabled', 'prefix': true},
    };
  }

  @override
  CacheUsageMetrics? parseUsageMetrics(
    Map<String, Object?> rawJson, {
    bool explicitCacheReused = false,
  }) {
    final usage = rawJson['usage'];
    if (usage is! Map) return null;
    final promptTokens =
        (usage['input_tokens'] as num?)?.toInt() ??
        (usage['prompt_tokens'] as num?)?.toInt() ??
        0;
    final inputDetails = usage['input_tokens_details'];
    final promptDetails = usage['prompt_tokens_details'];
    final cachedTokens =
        (inputDetails is Map
            ? (inputDetails['cached_tokens'] as num?)?.toInt()
            : null) ??
        (promptDetails is Map
            ? (promptDetails['cached_tokens'] as num?)?.toInt()
            : null) ??
        0;
    final outputTokens =
        (usage['output_tokens'] as num?)?.toInt() ??
        (usage['completion_tokens'] as num?)?.toInt() ??
        0;
    if (promptTokens == 0 && cachedTokens == 0 && outputTokens == 0) {
      return null;
    }
    return CacheUsageMetrics(
      providerLabel: '豆包方舟',
      promptTokens: promptTokens,
      cachedTokens: cachedTokens,
      outputTokens: outputTokens,
      explicitCacheReused: explicitCacheReused,
    );
  }
}

class DeepSeekCacheStrategy implements ProviderCacheStrategy {
  const DeepSeekCacheStrategy();

  @override
  AiProviderId get providerId => AiProviderId.deepseek;

  @override
  int get explicitCacheMinTokens => 1024;

  @override
  Map<String, Object?> buildRealtimeCacheOptions({
    required bool enabled,
    String? resumptionHandle,
  }) {
    return const <String, Object?>{};
  }

  @override
  CacheUsageMetrics? parseUsageMetrics(
    Map<String, Object?> rawJson, {
    bool explicitCacheReused = false,
  }) {
    final usage = rawJson['usage'];
    if (usage is! Map) return null;
    final details = usage['prompt_tokens_details'];
    final cachedTokens =
        (usage['prompt_cache_hit_tokens'] as num?)?.toInt() ??
        (details is Map ? (details['cached_tokens'] as num?)?.toInt() : null) ??
        0;
    final missTokens = (usage['prompt_cache_miss_tokens'] as num?)?.toInt();
    final promptTokens =
        (usage['prompt_tokens'] as num?)?.toInt() ??
        (missTokens != null ? cachedTokens + missTokens : 0);
    final outputTokens = (usage['completion_tokens'] as num?)?.toInt() ?? 0;
    if (promptTokens == 0 && cachedTokens == 0 && outputTokens == 0) {
      return null;
    }
    return CacheUsageMetrics(
      providerLabel: 'DeepSeek',
      promptTokens: promptTokens,
      cachedTokens: cachedTokens,
      outputTokens: outputTokens,
      explicitCacheReused: explicitCacheReused,
    );
  }
}

class OpenAiCompatibleCacheStrategy implements ProviderCacheStrategy {
  const OpenAiCompatibleCacheStrategy(this.providerId, this.label);

  @override
  final AiProviderId providerId;
  final String label;

  @override
  int get explicitCacheMinTokens => 1024;

  @override
  Map<String, Object?> buildRealtimeCacheOptions({
    required bool enabled,
    String? resumptionHandle,
  }) {
    return const <String, Object?>{};
  }

  @override
  CacheUsageMetrics? parseUsageMetrics(
    Map<String, Object?> rawJson, {
    bool explicitCacheReused = false,
  }) {
    final usage = rawJson['usage'];
    if (usage is! Map) return null;
    final promptTokens = (usage['prompt_tokens'] as num?)?.toInt() ?? 0;
    final details = usage['prompt_tokens_details'];
    final cachedTokens = details is Map
        ? (details['cached_tokens'] as num?)?.toInt() ?? 0
        : 0;
    final outputTokens = (usage['completion_tokens'] as num?)?.toInt() ?? 0;
    if (promptTokens == 0 && cachedTokens == 0 && outputTokens == 0) {
      return null;
    }
    return CacheUsageMetrics(
      providerLabel: label,
      promptTokens: promptTokens,
      cachedTokens: cachedTokens,
      outputTokens: outputTokens,
      explicitCacheReused: explicitCacheReused,
    );
  }
}

/// Shared caching & token-cost optimizer managing deterministic fingerprints,
/// explicit cache handles with TTL safety margins, and per-provider strategies.
class PromptCacheOptimizer {
  PromptCacheOptimizer({Map<AiProviderId, ProviderCacheStrategy>? strategies})
    : _strategies = <AiProviderId, ProviderCacheStrategy>{
        AiProviderId.google: const GoogleGeminiCacheStrategy(),
        AiProviderId.doubao: const DoubaoArkCacheStrategy(),
        AiProviderId.minicpm: const OpenAiCompatibleCacheStrategy(
          AiProviderId.minicpm,
          'MiniCPM-o',
        ),
        AiProviderId.deepseek: const DeepSeekCacheStrategy(),
        AiProviderId.customOpenAi: const OpenAiCompatibleCacheStrategy(
          AiProviderId.customOpenAi,
          'OpenAI 兼容',
        ),
        ...?strategies,
      };

  final Map<AiProviderId, ProviderCacheStrategy> _strategies;
  final Map<String, CachedHandleEntry> _handles = <String, CachedHandleEntry>{};

  ProviderCacheStrategy strategyFor(AiProviderId id) {
    return _strategies[id] ??
        OpenAiCompatibleCacheStrategy(id, AiProviderRegistry.of(id).shortName);
  }

  /// Conservative token estimate (handles CJK dense tokenization + ASCII words).
  int estimateTokens(String text) {
    if (text.isEmpty) return 0;
    var cjkCount = 0;
    var otherCount = 0;
    for (final rune in text.runes) {
      if (rune >= 0x4E00 && rune <= 0x9FFF) {
        cjkCount += 1;
      } else {
        otherCount += 1;
      }
    }
    return (cjkCount * 1.5 + otherCount * 0.35).ceil();
  }

  /// Deterministic 64-bit FNV-1a fingerprint (no external crypto dependency).
  String computeFingerprint(String content) {
    const int fnvOffsetBasis = 0xcbf29ce484222325;
    const int fnvPrime = 0x100000001b3;
    var hash = fnvOffsetBasis;
    for (final unit in content.codeUnits) {
      hash ^= unit;
      hash = (hash * fnvPrime) & 0x7fffffffffffffff;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }

  String _cacheSlotKey(AiProviderId providerId, String model, String fp) {
    return '${providerId.storageKey}::$model::$fp';
  }

  bool shouldCreateExplicitCache({
    required AiProviderId providerId,
    required bool enabled,
    required StructuredPromptPayload prompt,
  }) {
    if (!enabled) return false;
    final minTokens = strategyFor(providerId).explicitCacheMinTokens;
    return estimateTokens(prompt.cacheablePrefix) >= minTokens;
  }

  CachedHandleEntry? lookupHandle({
    required AiProviderId providerId,
    required String model,
    required String fingerprint,
  }) {
    final key = _cacheSlotKey(providerId, model, fingerprint);
    final entry = _handles[key];
    if (entry == null) return null;
    if (entry.isExpired) {
      _handles.remove(key);
      return null;
    }
    return entry;
  }

  void storeHandle({
    required AiProviderId providerId,
    required String model,
    required String fingerprint,
    required String handleId,
    Duration ttl = const Duration(seconds: 300),
    Duration safetyMargin = const Duration(seconds: 20),
  }) {
    final effectiveTtl = ttl > safetyMargin ? ttl - safetyMargin : ttl;
    final key = _cacheSlotKey(providerId, model, fingerprint);
    _handles[key] = CachedHandleEntry(
      providerId: providerId,
      model: model,
      fingerprint: fingerprint,
      handleId: handleId,
      expiresAt: DateTime.now().add(effectiveTtl),
    );
  }

  void invalidateHandle({
    required AiProviderId providerId,
    required String model,
    required String fingerprint,
  }) {
    _handles.remove(_cacheSlotKey(providerId, model, fingerprint));
  }

  void clear() => _handles.clear();
}
