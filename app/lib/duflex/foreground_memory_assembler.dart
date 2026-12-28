import '../core/cache/prompt_cache_optimizer.dart';
import '../core/llm/llm_provider_client.dart';
import '../core/plugins/nook_plugin_contract.dart';
import '../core/plugins/plugin_registry.dart';
import '../core/protocol/o5_events.dart';
import '../core/slots/phase2_slots.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/avatar_models.dart';
import '../storage/app_database.dart';
import '../core/bus/agent_bus.dart';

/// Assembles cold/warm layered foreground context in cache-optimal order:
/// 1. Invariant DuFlex persona rules (`staticPrefix`, zero timestamps/UUIDs)
/// 2. Active plugin manifest + `semiStatic` plugin blocks (`PET_SOUL.md`, pinned
///    user preferences, recent 3-day digests) -> `semiStaticContext`
/// 3. Dynamic active avatar + `dynamicSuffix` plugin blocks (energy battery,
///    today's upcoming schedule, extra providers) -> `dynamicSuffix`
class ForegroundMemoryAssembler {
  ForegroundMemoryAssembler({
    required AppDatabase database,
    this.pluginRegistry,
    this.agentBus,
    this.llmClient,
    this.extraProviders = const <ContextProvider>[],
  }) : _db = database;

  final AppDatabase _db;
  final NookPluginRegistry? pluginRegistry;
  final AgentBus? agentBus;
  final LlmProviderClient? llmClient;
  final List<ContextProvider> extraProviders;

  /// Invariant prefix shared byte-for-byte across calls for KV cache efficiency.
  static const String _staticPersonaPrefix = '''
你是 Omni-Nook 的全双工语音陪伴伙伴，与用户像真朋友一样自然相处。
请严格遵守 DuFlex 语音陪伴分寸感与反讨好原则：
1. 口语化短句回应：每轮回复优先 1~3 句自然口语，轻松有温度，绝不用“第一、第二、第三”的播音腔列表；
2. 尊重插话与思考停顿：用户随时插话时立刻让出话语权；用户短暂思考沉默时保持安静陪伴，不频繁催促；
3. 真诚而非盲目迎合：先接住情绪，再在需要时像老朋友一样温和给出清醒提醒或轻量建议；
4. 自主合理调用已激活插件：仅当对话中真正涉及记忆检索、偏好/宠物设定更新、手帐瞬间记录或能量日程调整时才调用对应插件工具，并口头轻声确认一句话；日常闲聊绝不滥用工具。
''';

  Future<({StructuredPromptPayload prompt, List<O5ToolDefinition> tools})>
  buildSessionBundle({
    required AvatarSkinType activeAvatar,
    required AppSettings settings,
    String? conversationId,
    String? latestCameraFrameBase64,
  }) async {
    final voicePreset = settings.activeRealtimeConfig.realtimeVoice;
    final semiStaticBuffer = StringBuffer();
    final dynamicBuffer = StringBuffer(
      '当前虚拟形象：${activeAvatar.displayName}'
      '${voicePreset.isNotEmpty ? "，音色：$voicePreset" : ""}。',
    );

    List<O5ToolDefinition> tools = const <O5ToolDefinition>[];

    final registry = pluginRegistry;
    if (registry != null) {
      final runtimeCtx = PluginRuntimeContext(
        database: _db,
        agentBus: agentBus ?? AgentBus(),
        llmClient: llmClient ?? LlmProviderClient(),
        settings: settings,
        activeAvatar: activeAvatar,
        conversationId: conversationId,
        latestCameraFrameBase64: latestCameraFrameBase64,
      );
      final assembled = await registry.assembleContext(runtimeCtx);
      if (assembled.activePluginManifestSummary.isNotEmpty) {
        semiStaticBuffer.writeln(assembled.activePluginManifestSummary);
        semiStaticBuffer.writeln();
      }
      if (assembled.semiStaticBlocks.isNotEmpty) {
        semiStaticBuffer.writeln(assembled.semiStaticBlocks);
      }
      if (assembled.dynamicBlocks.isNotEmpty) {
        dynamicBuffer
          ..writeln()
          ..writeln(assembled.dynamicBlocks);
      }
      tools = assembled.realtimeTools;
    } else {
      // Legacy fallback when constructed without a PluginRegistry (e.g. unit tests).
      final recentNotes = await _db.getRecentDailyNotes(limit: 3);
      if (recentNotes.isNotEmpty) {
        semiStaticBuffer.writeln('以下是用户最近 3 天的每日笔记浓缩记忆（仅作自然上下文，不必刻意复述）：');
        for (final note in recentNotes.reversed) {
          final summary = note.summaryShort.trim().isNotEmpty
              ? note.summaryShort.trim()
              : note.title;
          semiStaticBuffer.writeln(
            '- [${note.dateKey}] ${note.title}：$summary',
          );
        }
      }
      tools = buildSessionTools();
    }

    for (final provider in extraProviders) {
      final fragment = await provider.collect();
      if (fragment != null && fragment.content.trim().isNotEmpty) {
        dynamicBuffer.write('\n[${fragment.label}] ${fragment.content.trim()}');
      }
    }

    return (
      prompt: StructuredPromptPayload(
        staticPrefix: _staticPersonaPrefix.trim(),
        semiStaticContext: semiStaticBuffer.toString().trim(),
        dynamicSuffix: dynamicBuffer.toString().trim(),
      ),
      tools: tools,
    );
  }

  Future<StructuredPromptPayload> buildStructuredPrompt({
    required AvatarSkinType activeAvatar,
    required AppSettings settings,
  }) async {
    final bundle = await buildSessionBundle(
      activeAvatar: activeAvatar,
      settings: settings,
    );
    return bundle.prompt;
  }

  List<O5ToolDefinition> buildSessionTools() {
    final registry = pluginRegistry;
    if (registry != null) {
      return <O5ToolDefinition>[
        for (final plugin in registry.activePlugins)
          for (final tool in plugin.buildAgentTools())
            if (tool.exposeToRealtimeVoice) tool.toO5Definition(),
      ];
    }
    return const <O5ToolDefinition>[
      O5ToolDefinition(
        name: 'generate_daily_note',
        description: '在后台异步整理今日对话并生成风格化每日笔记。用户口头提出总结今日对话或记笔记时调用。',
        parameters: <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'style_id': <String, Object?>{
              'type': 'string',
              'description':
                  '可选文风 ID（warm_letter | bullet_journal | prose_diary）',
            },
          },
        },
      ),
    ];
  }
}
