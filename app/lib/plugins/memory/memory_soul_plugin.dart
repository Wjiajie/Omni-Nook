import 'package:uuid/uuid.dart';

import '../../core/bus/agent_bus.dart';
import '../../core/plugins/nook_plugin_contract.dart';
import '../../domain/models/call_models.dart';
import '../../storage/app_database.dart';
import 'hybrid_memory_engine.dart';
import 'pet_soul_store.dart';

/// Plugin 0: Dual-Mode Memory & Pet Soul Plugin (`memory_soul`).
///
/// Part A — Pet's own evolving persona & user agreements (`PET_SOUL.md`).
/// Part B — User facts & preference evolution (`ADD/UPDATE/SUPERSEDE`) plus
///          episodic summaries retrieved via SQLite FTS5 + Float32 Vector RRF.
class MemorySoulPlugin implements NookPlugin {
  MemorySoulPlugin({required this.soulStore, required this.memoryEngine});

  static const String pluginId = 'memory_soul';

  final PetSoulStore soulStore;
  final HybridMemoryEngine memoryEngine;
  final Uuid _uuid = const Uuid();

  @override
  PluginManifest get manifest => const PluginManifest(
    id: pluginId,
    name: '双模记忆与宠物灵魂',
    tagline: '记住关于你的偏好与过往，也维护宠物自己的性格设定',
    description:
        '分为两部分：① 用户信息库（支持对话摘要入库、关键词+语义混合检索 RAG 及偏好持续修正）；'
        '② 虚拟宠物自身灵魂档案 PET_SOUL.md（性格、喜好与相处约定）。',
    capabilitiesSummary:
        '可按需混合检索历史记忆、持续记录或修正用户偏好，以及按用户要求修订宠物自身性格与称呼设定（PET_SOUL.md）。',
    defaultEnabled: true,
    canDisable: true,
  );

  @override
  Future<void> onActivate(PluginRuntimeContext ctx) async {
    await soulStore.loadMarkdown();
  }

  @override
  Future<void> onDeactivate() async {}

  @override
  Future<List<PluginContextBlock>> collectContextBlocks(
    PluginRuntimeContext ctx,
  ) async {
    final blocks = <PluginContextBlock>[];

    // 1. Pet Soul (PET_SOUL.md) -> semiStatic tier for KV cache hits
    final soulMd = await soulStore.loadMarkdown();
    if (soulMd.trim().isNotEmpty) {
      blocks.add(
        PluginContextBlock(
          pluginId: pluginId,
          label: '宠物自身灵魂档案 (PET_SOUL.md)',
          content: soulMd,
          tier: ContextCacheTier.semiStatic,
          priority: 10,
        ),
      );
    }

    // 2. Active user facts & preferences -> semiStatic tier
    final activeFacts = await ctx.database.getActiveUserFacts(limit: 20);
    final coreFacts = activeFacts
        .where((UserFact f) => f.category != 'open_loop')
        .take(12)
        .toList();
    if (coreFacts.isNotEmpty) {
      final buf = StringBuffer();
      for (final f in coreFacts) {
        final pinMark = f.pinned ? '★ ' : '';
        buf.writeln('- $pinMark[${f.category}] ${f.factKey}：${f.factValue}');
      }
      blocks.add(
        PluginContextBlock(
          pluginId: pluginId,
          label: '已知用户画像与最新偏好（持续修正版，不必生硬复述）',
          content: buf.toString().trim(),
          tier: ContextCacheTier.semiStatic,
          priority: 20,
        ),
      );
    }

    // 3. Open loops & recent episodic highlights -> dynamicSuffix tier
    final openLoops = activeFacts
        .where((UserFact f) => f.category == 'open_loop')
        .take(5)
        .toList();
    final recentEpisodes = await ctx.database.getAllEpisodicMemories(limit: 3);
    final dynamicBuf = StringBuffer();
    if (openLoops.isNotEmpty) {
      dynamicBuf.writeln('用户近期未闭环的小事（合适时可自然关心后续）：');
      for (final item in openLoops) {
        dynamicBuf.writeln('- ${item.factKey}：${item.factValue}');
      }
    }
    if (recentEpisodes.isNotEmpty) {
      dynamicBuf.writeln('最近几次对话浓缩记忆：');
      for (final ep in recentEpisodes.reversed) {
        dynamicBuf.writeln('- [${ep.dateKey}] ${ep.summary}');
      }
    }
    if (dynamicBuf.isNotEmpty) {
      blocks.add(
        PluginContextBlock(
          pluginId: pluginId,
          label: '近期情景记忆与待跟进事项',
          content: dynamicBuf.toString().trim(),
          tier: ContextCacheTier.dynamicSuffix,
          priority: 25,
        ),
      );
    }

    return blocks;
  }

  @override
  List<NookAgentTool> buildAgentTools() {
    return <NookAgentTool>[
      NookAgentTool(
        pluginId: pluginId,
        name: 'recall_user_memory',
        description:
            '使用关键词与语义混合检索（Hybrid RAG）查询用户过往聊过的事件、人物、灵感或偏好。'
            '当用户问“你还记得……吗”或需要参考历史上下文时调用。',
        parametersJsonSchema: const <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'query': <String, Object?>{
              'type': 'string',
              'description': '需要检索的问题或关键词',
            },
            'limit': <String, Object?>{
              'type': 'integer',
              'description': '返回条数，默认 5',
            },
          },
          'required': <String>['query'],
        },
        handler: _handleRecallMemory,
      ),
      NookAgentTool(
        pluginId: pluginId,
        name: 'upsert_user_preference',
        description:
            '记录或修正用户的长期偏好、生活习惯、重要关系或待跟进小事。若同类偏好发生变化，会自动将旧偏好标记为已替代并更新为最新值。',
        parametersJsonSchema: const <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'category': <String, Object?>{
              'type': 'string',
              'description': '分类：preference | profile | relationship | habit | taboo | open_loop',
            },
            'fact_key': <String, Object?>{
              'type': 'string',
              'description': '简洁稳定的属性键，如“咖啡偏好”“宠物名字”“本周汇报”',
            },
            'fact_value': <String, Object?>{
              'type': 'string',
              'description': '具体事实或最新偏好内容',
            },
            'pinned': <String, Object?>{
              'type': 'boolean',
              'description': '是否置顶为核心长期记忆',
            },
          },
          'required': <String>['fact_key', 'fact_value'],
        },
        handler: _handleUpsertPreference,
      ),
      NookAgentTool(
        pluginId: pluginId,
        name: 'update_pet_soul',
        description:
            '更新虚拟宠物自身的性格、称呼、自身偏好或与主人的相处约定（写入 PET_SOUL.md）。'
            '当用户给宠物改名、调整说话风格或定下相处规矩时调用。',
        parametersJsonSchema: const <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'section': <String, Object?>{
              'type': 'string',
              'description': '章节名，如“基础身份与称呼”“性格底色与说话分寸”“自身的小偏好与生活感”“与主人的相处约定”',
            },
            'entry': <String, Object?>{
              'type': 'string',
              'description': '要写入的新设定条目',
            },
            'reason': <String, Object?>{
              'type': 'string',
              'description': '变更说明',
            },
          },
          'required': <String>['section', 'entry'],
        },
        handler: _handleUpdatePetSoul,
      ),
    ];
  }

  Future<PluginToolResult> _handleRecallMemory(
    Map<String, Object?> args,
    PluginRuntimeContext ctx,
  ) async {
    final query = (args['query'] as String? ?? '').trim();
    final limit = ((args['limit'] as num?)?.toInt() ?? 5).clamp(1, 10);
    if (query.isEmpty) {
      return const PluginToolResult(
        ok: false,
        spokenAck: '想让我回忆哪件事呢？再多给我一点线索吧。',
      );
    }

    final hits = await memoryEngine.searchHybrid(
      query,
      limit: limit,
      embedderOverride: (String text) => ctx.llmClient.embedText(
        config: ctx.settings.effectiveNoteConfig,
        text: text,
      ),
    );
    if (hits.isEmpty) {
      return PluginToolResult(
        ok: true,
        spokenAck: '我翻了下记忆本，关于“$query”暂时还没记下相关记录。',
        data: const <String, Object?>{'hits': <Object?>[]},
      );
    }

    final digest = hits
        .map((HybridMemoryMatch m) => '[${m.title}] ${m.content}')
        .join('；');
    return PluginToolResult(
      ok: true,
      spokenAck: '我记得这些相关片段：$digest',
      data: <String, Object?>{
        'hits': hits
            .map(
              (HybridMemoryMatch m) => <String, Object?>{
                'id': m.id,
                'kind': m.kind,
                'title': m.title,
                'content': m.content,
                'fts': m.matchedByFts,
                'vector': m.matchedByVector,
              },
            )
            .toList(),
      },
    );
  }

  Future<PluginToolResult> _handleUpsertPreference(
    Map<String, Object?> args,
    PluginRuntimeContext ctx,
  ) async {
    final category = (args['category'] as String? ?? 'preference').trim();
    final key = (args['fact_key'] as String? ?? '').trim();
    final value = (args['fact_value'] as String? ?? '').trim();
    final pinned = args['pinned'] as bool?;

    if (key.isEmpty || value.isEmpty) {
      return const PluginToolResult(ok: false, spokenAck: '这条偏好还缺一点信息，我先不乱记啦。');
    }

    final outcome = await memoryEngine.upsertPreference(
      category: category,
      factKey: key,
      factValue: value,
      sourceConversationId: ctx.conversationId,
      pinned: pinned,
    );

    final actionText = outcome.superseded != null
        ? '已修正「$key」：${outcome.superseded!.factValue} → $value'
        : '已记住「$key」：$value';

    ctx.agentBus.publish(
      BusMessage(
        id: _uuid.v4(),
        topic: BusTopics.memoryUpdated,
        priority: BusPriority.normal,
        summary: actionText,
        bodyRef: outcome.saved.id,
        source: 'plugin:$pluginId',
        payload: <String, Object?>{
          'factKey': key,
          'factValue': value,
          'wasUpdated': outcome.superseded != null,
        },
      ),
    );

    return PluginToolResult(
      ok: true,
      spokenAck: outcome.superseded != null
          ? '好呀，我把你的$key更新成$value啦，旧的我已经划掉了。'
          : '记在小本本里啦，我会记住你的$key是$value。',
      data: <String, Object?>{'id': outcome.saved.id},
    );
  }

  Future<PluginToolResult> _handleUpdatePetSoul(
    Map<String, Object?> args,
    PluginRuntimeContext ctx,
  ) async {
    final section = (args['section'] as String? ?? '与主人的相处约定').trim();
    final entry = (args['entry'] as String? ?? '').trim();
    final reason = (args['reason'] as String? ?? '对话中按主人要求更新设定').trim();
    if (entry.isEmpty) {
      return const PluginToolResult(ok: false, spokenAck: '我还不太确定你想帮我改哪项设定。');
    }

    final rev = await soulStore.patchSection(
      sectionHeading: section,
      entryLine: entry,
      changeNote: reason,
      updatedBy: 'agent',
    );

    ctx.agentBus.publish(
      BusMessage(
        id: _uuid.v4(),
        topic: BusTopics.petSoulUpdated,
        priority: BusPriority.normal,
        summary: '已更新 PET_SOUL.md（$section）：$entry',
        bodyRef: rev.id,
        source: 'plugin:$pluginId',
        payload: <String, Object?>{'section': section, 'entry': entry},
      ),
    );

    return PluginToolResult(
      ok: true,
      spokenAck: '收到！我已经把这条新设定写进我的小档案里啦。',
      data: <String, Object?>{'revisionId': rev.id},
    );
  }

  @override
  Future<void> evaluateTurn(
    ConversationEvalSnapshot snapshot,
    PluginRuntimeContext ctx,
  ) async {
    final userText = snapshot.userText.trim();
    if (userText.length < 6) return;

    // 1. Persist concise episodic summary indexed for FTS5 + Vector hybrid search.
    final summary = snapshot.assistantText.trim().isNotEmpty
        ? '用户提到：$userText（伙伴回应：${_clip(snapshot.assistantText.trim(), 70)}）'
        : '用户提到：$userText';
    final emotion = _detectSimpleEmotion(userText);

    await memoryEngine.recordEpisode(
      dateKey: snapshot.dateKey,
      summary: summary,
      keywords: userText,
      emotionTag: emotion,
      conversationId: snapshot.conversationId,
      embedderOverride: (String text) => ctx.llmClient.embedText(
        config: ctx.settings.effectiveNoteConfig,
        text: text,
      ),
    );

    // 2. Offline-safe heuristic extraction for explicit pet naming / agreements
    // so basic personalizations work even without a separate LLM sidecar pass.
    final renameMatch = RegExp(
      r'(?:以后你就叫|给你起名叫|以后叫你)([\u4e00-\u9fffA-Za-z0-9]{1,8})',
    ).firstMatch(userText);
    if (renameMatch != null) {
      final newName = renameMatch.group(1)!;
      await _handleUpdatePetSoul(<String, Object?>{
        'section': '基础身份与称呼',
        'entry': '主人新起的名字：$newName',
        'reason': '主人对话中为宠物命名',
      }, ctx);
    }
  }

  @override
  StageCardNotice? mapBusMessageToCard(BusMessage message) {
    if (message.topic == BusTopics.petSoulUpdated) {
      return StageCardNotice(
        id: message.id,
        title: '宠物灵魂档案已更新',
        subtitle: message.summary,
        type: StageNoticeType.memoryUpdated,
        actionLabel: '查看档案',
        pluginId: pluginId,
      );
    }
    if (message.topic == BusTopics.memoryUpdated) {
      return StageCardNotice(
        id: message.id,
        title: '已记入 Nook 记忆本',
        subtitle: message.summary,
        type: StageNoticeType.memoryUpdated,
        actionLabel: '查看记忆',
        pluginId: pluginId,
      );
    }
    return null;
  }

  String _detectSimpleEmotion(String text) {
    if (RegExp(r'累|疲惫|烦|焦虑|压力|难过|崩溃|委屈|头疼').hasMatch(text)) {
      return '低电量/倾诉';
    }
    if (RegExp(r'开心|顺利|太棒|高兴|成功|治愈|喜欢').hasMatch(text)) {
      return '愉悦';
    }
    if (RegExp(r'灵感|想法|计划|决定|总结').hasMatch(text)) {
      return '思考';
    }
    return '日常';
  }

  String _clip(String s, int maxLen) =>
      s.length <= maxLen ? s : '${s.substring(0, maxLen)}…';
}
