import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/call_models.dart';
import '../../storage/app_database.dart';
import '../bus/agent_bus.dart';
import '../cache/prompt_cache_optimizer.dart';
import '../protocol/o5_events.dart';
import 'nook_plugin_contract.dart';

/// Assembled plugin prompt fragments in strict KV-cache-friendly order.
@immutable
class AssembledPluginContext {
  const AssembledPluginContext({
    required this.activePluginManifestSummary,
    required this.semiStaticBlocks,
    required this.dynamicBlocks,
    required this.realtimeTools,
  });

  final String activePluginManifestSummary;
  final String semiStaticBlocks;
  final String dynamicBlocks;
  final List<O5ToolDefinition> realtimeTools;
}

/// Microkernel registry managing hot-pluggable [NookPlugin] lifecycle,
/// deterministic KV-cache-safe prompt assembly, MCP-isomorphic tool dispatch,
/// and T2 dual-brain Sidecar Co-Processor evaluation.
class NookPluginRegistry {
  NookPluginRegistry({
    required AppDatabase database,
    required AgentBus agentBus,
    List<NookPlugin> initialPlugins = const <NookPlugin>[],
  }) : _db = database,
       _bus = agentBus {
    for (final plugin in initialPlugins) {
      register(plugin);
    }
  }

  final AppDatabase _db;
  final AgentBus _bus;
  final Uuid _uuid = const Uuid();

  /// Preserves deterministic registration order so KV Prefix Cache never shifts.
  final List<NookPlugin> _orderedPlugins = <NookPlugin>[];
  final Map<String, NookPlugin> _pluginsById = <String, NookPlugin>{};
  final Map<String, bool> _enabledStates = <String, bool>{};
  final StreamController<Map<String, bool>> _stateController =
      StreamController<Map<String, bool>>.broadcast();

  bool _hydrated = false;

  List<NookPlugin> get allPlugins =>
      List<NookPlugin>.unmodifiable(_orderedPlugins);

  Stream<Map<String, bool>> get enabledStatesStream => _stateController.stream;

  Map<String, bool> get enabledStatesSnapshot =>
      Map<String, bool>.unmodifiable(_enabledStates);

  void register(NookPlugin plugin) {
    final id = plugin.manifest.id;
    if (_pluginsById.containsKey(id)) return;
    _orderedPlugins.add(plugin);
    _pluginsById[id] = plugin;
    _enabledStates[id] = plugin.manifest.defaultEnabled;
  }

  NookPlugin? pluginById(String id) => _pluginsById[id];

  bool isEnabled(String pluginId) {
    final plugin = _pluginsById[pluginId];
    if (plugin == null) return false;
    return _enabledStates[pluginId] ?? plugin.manifest.defaultEnabled;
  }

  List<NookPlugin> get activePlugins => _orderedPlugins
      .where((NookPlugin p) => isEnabled(p.manifest.id))
      .toList(growable: false);

  /// Loads persisted plugin toggle states from SQLite (idempotent).
  Future<void> hydrate(PluginRuntimeContext ctx) async {
    if (_hydrated) return;
    final rows = await _db.getAllPluginStates();
    final persisted = <String, bool>{
      for (final row in rows) row.pluginId: row.enabled,
    };
    for (final plugin in _orderedPlugins) {
      final id = plugin.manifest.id;
      final enabled = persisted[id] ?? plugin.manifest.defaultEnabled;
      _enabledStates[id] = enabled;
      if (!persisted.containsKey(id)) {
        await _db.upsertPluginState(pluginId: id, enabled: enabled);
      }
      if (enabled) {
        await plugin.onActivate(ctx);
      }
    }
    _hydrated = true;
    _emitStates();
  }

  Future<void> setPluginEnabled({
    required String pluginId,
    required bool enabled,
    required PluginRuntimeContext ctx,
  }) async {
    final plugin = _pluginsById[pluginId];
    if (plugin == null) return;
    if (!enabled && !plugin.manifest.canDisable) return;

    final previous = isEnabled(pluginId);
    _enabledStates[pluginId] = enabled;
    await _db.upsertPluginState(pluginId: pluginId, enabled: enabled);

    if (enabled && !previous) {
      await plugin.onActivate(ctx);
    } else if (!enabled && previous) {
      await plugin.onDeactivate();
    }

    _bus.publish(
      BusMessage(
        id: _uuid.v4(),
        topic: BusTopics.pluginStateChanged,
        priority: BusPriority.normal,
        summary: '${plugin.manifest.name}已${enabled ? "开启" : "停用"}',
        source: 'ui',
        payload: <String, Object?>{'pluginId': pluginId, 'enabled': enabled},
      ),
    );
    _emitStates();
  }

  /// Assembles progressive-disclosure manifest + KV-cache-ordered context blocks
  /// + active realtime voice tool declarations.
  Future<AssembledPluginContext> assembleContext(
    PluginRuntimeContext ctx,
  ) async {
    await hydrate(ctx);
    final active = activePlugins;

    final manifestBuf = StringBuffer();
    final semiStaticList = <PluginContextBlock>[];
    final dynamicList = <PluginContextBlock>[];
    final tools = <O5ToolDefinition>[];

    if (active.isNotEmpty) {
      manifestBuf.writeln('当前已激活的个人能力插件（你可自主决定是否在合适时机调用，日常纯闲聊不必强行调用）：');
      for (final plugin in active) {
        manifestBuf.writeln(
          '- 【${plugin.manifest.name} (${plugin.manifest.id})】：${plugin.manifest.capabilitiesSummary}',
        );
        try {
          final blocks = await plugin.collectContextBlocks(ctx);
          for (final block in blocks) {
            if (block.content.trim().isEmpty) continue;
            if (block.tier == ContextCacheTier.semiStatic) {
              semiStaticList.add(block);
            } else {
              dynamicList.add(block);
            }
          }
        } catch (_) {
          // Isolate plugin context collection errors so live voice never breaks.
        }
        for (final tool in plugin.buildAgentTools()) {
          if (tool.exposeToRealtimeVoice) {
            tools.add(tool.toO5Definition());
          }
        }
      }
    }

    // Sort by explicit priority (ties keep deterministic registration order).
    semiStaticList.sort((a, b) => a.priority.compareTo(b.priority));
    dynamicList.sort((a, b) => a.priority.compareTo(b.priority));

    String formatBlocks(List<PluginContextBlock> blocks) {
      return blocks
          .map((PluginContextBlock b) => '### ${b.label}\n${b.content.trim()}')
          .join('\n\n');
    }

    return AssembledPluginContext(
      activePluginManifestSummary: manifestBuf.toString().trim(),
      semiStaticBlocks: formatBlocks(semiStaticList),
      dynamicBlocks: formatBlocks(dynamicList),
      realtimeTools: tools,
    );
  }

  /// Dispatches a tool call strictly against currently **active** plugins.
  Future<PluginToolResult> dispatchToolCall({
    required String toolName,
    required String argsRawJson,
    required PluginRuntimeContext ctx,
  }) async {
    await hydrate(ctx);
    final tool = _findActiveTool(toolName);
    if (tool == null) {
      return PluginToolResult(
        ok: false,
        spokenAck: '这个功能插件当前还没有开启哦，你可以在插件百宝箱里打开后再试试。',
        errorMessage:
            'Tool "$toolName" is unavailable or its plugin is disabled.',
      );
    }

    Map<String, Object?> parsedArgs;
    try {
      final decoded = argsRawJson.trim().isEmpty
          ? const <String, Object?>{}
          : jsonDecode(argsRawJson);
      parsedArgs = decoded is Map
          ? decoded.map((Object? k, Object? v) => MapEntry('$k', v))
          : const <String, Object?>{};
    } catch (_) {
      parsedArgs = const <String, Object?>{};
    }

    try {
      return await tool.handler(parsedArgs, ctx);
    } catch (e) {
      return PluginToolResult(
        ok: false,
        spokenAck: '刚才处理这个小任务时出了点小状况，我待会儿再试一次。',
        errorMessage: '$e',
      );
    }
  }

  /// T2 Dual-Brain Sidecar Co-Processor & Evaluators:
  /// 1. Runs every active plugin's local/async `evaluateTurn` hook;
  /// 2. Optionally executes a single compact cached text-LLM routing pass when
  ///    explicit credentials are available so providers without native voice
  ///    function calling (e.g. Doubao V3) still trigger plugin actions reliably.
  Future<List<PluginToolResult>> runSidecarTurnPipeline({
    required ConversationEvalSnapshot snapshot,
    required PluginRuntimeContext ctx,
    bool enableLlmCoProcessor = true,
  }) async {
    await hydrate(ctx);
    final active = activePlugins;
    if (active.isEmpty) return const <PluginToolResult>[];

    final results = <PluginToolResult>[];

    // Phase A: Every active plugin runs its own lightweight evaluator hook.
    for (final plugin in active) {
      try {
        await plugin.evaluateTurn(snapshot, ctx);
      } catch (_) {
        // Isolate background evaluator failures.
      }
    }

    // Phase B: Optional T2 LLM Sidecar Router for non-native-tool voice engines
    // or implicit complex intents when user spoke substantive content.
    final config = ctx.settings.effectiveNoteConfig;
    if (enableLlmCoProcessor &&
        config.hasLlmCredentials &&
        snapshot.userText.trim().length >= 6) {
      final sidecarResults = await _runLlmSidecarToolRouter(
        snapshot: snapshot,
        ctx: ctx,
        activePlugins: active,
      );
      results.addAll(sidecarResults);
    }

    return results;
  }

  Future<List<PluginToolResult>> _runLlmSidecarToolRouter({
    required ConversationEvalSnapshot snapshot,
    required PluginRuntimeContext ctx,
    required List<NookPlugin> activePlugins,
  }) async {
    final availableTools = <NookAgentTool>[
      for (final p in activePlugins) ...p.buildAgentTools(),
    ];
    if (availableTools.isEmpty) return const <PluginToolResult>[];

    final toolCatalog = availableTools
        .map(
          (NookAgentTool t) =>
              '- ${t.name}: ${t.description} | schema=${jsonEncode(t.parametersJsonSchema)}',
        )
        .join('\n');

    final prompt = StructuredPromptPayload(
      staticPrefix: '''
你是 Omni-Nook 的后台插件协处理器（T2 Sidecar Co-Processor）。
请分析用户刚刚与虚拟宠物的一轮对话，判断是否有**明确需要落盘的个人数据操作**（如用户表达新偏好/修正旧偏好、要求给宠物改名或改性格、表达疲惫想调整日程或新增待办、要求记录手帐瞬间）。
规则：
1. 若只是普通闲聊且无明确数据变更，严格返回 `{"actions":[]}`；
2. 仅允许调用下面列出的已激活工具，绝不捏造未提到的事实；
3. 只输出合法 JSON，不要任何解释或代码块标记。
格式：{"actions":[{"tool":"工具名","args":{...}}]}
''',
      semiStaticContext: '当前已激活工具清单：\n$toolCatalog',
      dynamicSuffix:
          '日期：${snapshot.dateKey}\n'
          '用户说：${snapshot.userText}\n'
          '宠物回复：${snapshot.assistantText}',
    );

    try {
      final completion = await ctx.llmClient.generate(
        config: ctx.settings.effectiveNoteConfig,
        prompt: prompt,
        enablePromptCaching: ctx.settings.enablePromptCaching,
      );
      final cleaned = _stripJsonFences(completion.text);
      final decoded = jsonDecode(cleaned);
      if (decoded is! Map) return const <PluginToolResult>[];
      final rawActions = decoded['actions'];
      if (rawActions is! List || rawActions.isEmpty) {
        return const <PluginToolResult>[];
      }

      final outputs = <PluginToolResult>[];
      for (final item in rawActions.take(3)) {
        if (item is! Map) continue;
        final name = item['tool'] as String? ?? '';
        if (name.isEmpty) continue;
        final argsMap = item['args'];
        final argsJson = jsonEncode(
          argsMap is Map ? argsMap : const <String, Object?>{},
        );
        final res = await dispatchToolCall(
          toolName: name,
          argsRawJson: argsJson,
          ctx: ctx,
        );
        outputs.add(res);
      }
      return outputs;
    } catch (_) {
      return const <PluginToolResult>[];
    }
  }

  /// Routes bus events through active plugins to produce stage UI notices.
  StageCardNotice? mapBusMessageToCard(BusMessage message) {
    for (final plugin in activePlugins) {
      final card = plugin.mapBusMessageToCard(message);
      if (card != null) return card;
    }
    return null;
  }

  NookAgentTool? _findActiveTool(String name) {
    for (final plugin in activePlugins) {
      for (final tool in plugin.buildAgentTools()) {
        if (tool.name == name) return tool;
      }
    }
    return null;
  }

  String _stripJsonFences(String raw) {
    var s = raw.trim();
    final match = RegExp(
      r'^```(?:json)?\s*\n([\s\S]*?)\n```$',
      caseSensitive: false,
    ).firstMatch(s);
    if (match != null) {
      s = (match.group(1) ?? '').trim();
    }
    return s;
  }

  void _emitStates() {
    if (!_stateController.isClosed) {
      _stateController.add(enabledStatesSnapshot);
    }
  }

  Future<void> dispose() async {
    await _stateController.close();
  }
}
