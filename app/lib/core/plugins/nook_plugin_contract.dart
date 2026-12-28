import 'package:flutter/foundation.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/avatar_models.dart';
import '../../domain/models/call_models.dart';
import '../../storage/app_database.dart';
import '../bus/agent_bus.dart';
import '../llm/llm_provider_client.dart';
import '../protocol/o5_events.dart';

/// Determines which KV-cache stability tier a plugin's context block belongs to.
enum ContextCacheTier {
  /// Stable across conversation turns (e.g. `PET_SOUL.md`, pinned user facts).
  /// Placed in `semiStaticContext` to maximize KV Prefix Cache hit rates.
  semiStatic,

  /// Frequently changing state (e.g. today's energy level & upcoming schedule).
  /// Placed in `dynamicSuffix` so it never invalidates the cached prefix.
  dynamicSuffix,
}

/// Metadata manifest describing an installable / toggleable Omni-Nook plugin.
@immutable
class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.name,
    required this.tagline,
    required this.description,
    required this.capabilitiesSummary,
    this.version = '1.0.0',
    this.defaultEnabled = true,
    this.canDisable = true,
    this.requiredPermissions = const <String>[],
  });

  final String id;
  final String name;
  final String tagline;
  final String description;

  /// One-line capability hint disclosed progressively to the realtime agent.
  final String capabilitiesSummary;
  final String version;
  final bool defaultEnabled;
  final bool canDisable;
  final List<String> requiredPermissions;
}

/// Context fragment injected by an active plugin into the agent's prompt.
@immutable
class PluginContextBlock {
  const PluginContextBlock({
    required this.pluginId,
    required this.label,
    required this.content,
    required this.tier,
    this.priority = 50,
  });

  final String pluginId;
  final String label;
  final String content;
  final ContextCacheTier tier;
  final int priority;
}

/// Result returned when an agent (or sidecar co-processor) invokes a plugin tool.
@immutable
class PluginToolResult {
  const PluginToolResult({
    required this.ok,
    required this.spokenAck,
    this.data = const <String, Object?>{},
    this.notice,
    this.errorMessage,
  });

  final bool ok;

  /// Short natural spoken confirmation returned to the voice model (1 sentence).
  final String spokenAck;
  final Map<String, Object?> data;
  final StageCardNotice? notice;
  final String? errorMessage;
}

/// Runtime dependencies passed into plugin tools and background evaluators.
@immutable
class PluginRuntimeContext {
  const PluginRuntimeContext({
    required this.database,
    required this.agentBus,
    required this.llmClient,
    required this.settings,
    required this.activeAvatar,
    this.conversationId,
    this.latestCameraFrameBase64,
  });

  final AppDatabase database;
  final AgentBus agentBus;
  final LlmProviderClient llmClient;
  final AppSettings settings;
  final AvatarSkinType activeAvatar;
  final String? conversationId;
  final String? latestCameraFrameBase64;
}

/// MCP JSON-Schema-isomorphic tool capability exposed by an active plugin.
class NookAgentTool {
  const NookAgentTool({
    required this.pluginId,
    required this.name,
    required this.description,
    required this.parametersJsonSchema,
    required this.handler,
    this.exposeToRealtimeVoice = true,
  });

  final String pluginId;
  final String name;
  final String description;
  final Map<String, Object?> parametersJsonSchema;
  final bool exposeToRealtimeVoice;
  final Future<PluginToolResult> Function(
    Map<String, Object?> args,
    PluginRuntimeContext ctx,
  )
  handler;

  O5ToolDefinition toO5Definition() {
    return O5ToolDefinition(
      name: name,
      description: description,
      parameters: parametersJsonSchema,
    );
  }
}

/// Snapshot passed to plugin `Evaluators` after a turn or session wraps up.
@immutable
class ConversationEvalSnapshot {
  const ConversationEvalSnapshot({
    required this.dateKey,
    required this.userText,
    required this.assistantText,
    this.conversationId,
    this.recentTranscript = const <TranscriptEntry>[],
    this.hadCameraFrame = false,
    this.isSessionEnd = false,
  });

  final String dateKey;
  final String userText;
  final String assistantText;
  final String? conversationId;
  final List<TranscriptEntry> recentTranscript;
  final bool hadCameraFrame;
  final bool isSessionEnd;
}

/// Four-dimensional plugin contract inspired by elizaOS (`Providers / Tools /
/// Evaluators / Services`) + OpenClaw progressive disclosure + MCP tool schemas.
abstract interface class NookPlugin {
  PluginManifest get manifest;

  Future<void> onActivate(PluginRuntimeContext ctx);

  Future<void> onDeactivate();

  /// 1. Providers: Inject concise state into prompt (cache-tier aware).
  Future<List<PluginContextBlock>> collectContextBlocks(
    PluginRuntimeContext ctx,
  );

  /// 2. Tools: Capabilities the agent can autonomously decide to invoke.
  List<NookAgentTool> buildAgentTools();

  /// 3. Evaluators: Asynchronous background hooks run via AgentBus after turns.
  Future<void> evaluateTurn(
    ConversationEvalSnapshot snapshot,
    PluginRuntimeContext ctx,
  );

  /// 4. Notice Mapping: Translates plugin bus topics into stage cards.
  StageCardNotice? mapBusMessageToCard(BusMessage message);
}
