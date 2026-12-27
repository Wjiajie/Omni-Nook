import '../../domain/models/provider_models.dart';
import '../cache/prompt_cache_optimizer.dart';
import 'doubao_realtime_session_engine.dart';
import 'gemini_live_session_engine.dart';
import 'realtime_session_client.dart';
import 'semantic_v5_session_engine.dart';

typedef RealtimeSessionBuilder = RealtimeSessionClient Function(
  PromptCacheOptimizer cacheOptimizer,
);

/// Extensible factory mapping [AiProviderId] to its realtime voice engine.
/// Future providers only need one additional entry in [_builders].
class RealtimeSessionRegistry {
  RealtimeSessionRegistry({
    PromptCacheOptimizer? cacheOptimizer,
    Map<AiProviderId, RealtimeSessionBuilder>? builders,
  }) : _cacheOptimizer = cacheOptimizer ?? PromptCacheOptimizer(),
       _builders = <AiProviderId, RealtimeSessionBuilder>{
         AiProviderId.google: (PromptCacheOptimizer opt) =>
             GeminiLiveSessionEngine(cacheOptimizer: opt),
         AiProviderId.doubao: (PromptCacheOptimizer opt) =>
             DoubaoRealtimeSessionEngine(cacheOptimizer: opt),
         AiProviderId.minicpm: (PromptCacheOptimizer _) =>
             SemanticV5SessionEngine(),
         ...?builders,
       };

  final PromptCacheOptimizer _cacheOptimizer;
  final Map<AiProviderId, RealtimeSessionBuilder> _builders;

  RealtimeSessionClient createFor(AiProviderId providerId) {
    final builder = _builders[providerId];
    if (builder == null) {
      throw UnsupportedError(
        '${AiProviderRegistry.of(providerId).displayName} 暂不支持实时语音通话。',
      );
    }
    return builder(_cacheOptimizer);
  }
}
