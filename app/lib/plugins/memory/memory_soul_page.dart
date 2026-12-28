import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../presentation/providers/app_providers.dart';
import '../../presentation/theme/nook_theme.dart';
import '../../storage/app_database.dart';
import 'hybrid_memory_engine.dart';

/// Plugin 0 Dedicated UI: Dual-Mode Memory & Pet Soul Notebook.
/// - Tab 1: User Memory Universe (structured preferences with pin/delete +
///          live Hybrid RAG FTS5 + Vector RRF search explorer).
/// - Tab 2: Pet's own inspectable & versioned `PET_SOUL.md` editor.
class MemorySoulPage extends ConsumerStatefulWidget {
  const MemorySoulPage({super.key});

  @override
  ConsumerState<MemorySoulPage> createState() => _MemorySoulPageState();
}

class _MemorySoulPageState extends ConsumerState<MemorySoulPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _soulController = TextEditingController();

  List<HybridMemoryMatch> _searchHits = const <HybridMemoryMatch>[];
  bool _searching = false;
  bool _soulLoaded = false;
  bool _savingSoul = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    Future<void>.microtask(_loadSoul);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _soulController.dispose();
    super.dispose();
  }

  Future<void> _loadSoul() async {
    final md = await ref.read(petSoulStoreProvider).loadMarkdown();
    if (!mounted) return;
    setState(() {
      _soulController.text = md;
      _soulLoaded = true;
    });
  }

  Future<void> _runHybridSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _searchHits = const <HybridMemoryMatch>[];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    final settings = ref.read(settingsControllerProvider);
    final hits = await ref
        .read(hybridMemoryEngineProvider)
        .searchHybrid(
          q,
          limit: 8,
          embedderOverride: (String text) => ref
              .read(llmProviderClientProvider)
              .embedText(config: settings.effectiveNoteConfig, text: text),
        );
    if (!mounted) return;
    setState(() {
      _searchHits = hits;
      _searching = false;
    });
  }

  Future<void> _openAddFactDialog() async {
    final keyCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    var category = 'preference';

    final ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, void Function(void Function()) setLocal) {
            return AlertDialog(
              title: const Text('新增或修正一条个人偏好'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children:
                          const <(String, String)>[
                            ('preference', '偏好'),
                            ('habit', '习惯'),
                            ('relationship', '重要的人'),
                            ('open_loop', '待跟进'),
                            ('taboo', '雷区'),
                          ].map(((String, String) item) {
                            return ChoiceChip(
                              label: Text(item.$2),
                              selected: category == item.$1,
                              onSelected: (_) =>
                                  setLocal(() => category = item.$1),
                            );
                          }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('memory_fact_key_field'),
                      controller: keyCtrl,
                      decoration: const InputDecoration(
                        labelText: '记忆标签（同名会自动修正旧值）',
                        hintText: '例如：咖啡偏好 / 宠物猫名字',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('memory_fact_value_field'),
                      controller: valCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: '具体内容',
                        hintText: '例如：戒冰美式了，现在偏爱热燕麦拿铁',
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  key: const Key('memory_fact_save_btn'),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('记进记忆本'),
                ),
              ],
            );
          },
        );
      },
    );

    if (ok == true &&
        keyCtrl.text.trim().isNotEmpty &&
        valCtrl.text.trim().isNotEmpty) {
      final outcome = await ref
          .read(hybridMemoryEngineProvider)
          .upsertPreference(
            category: category,
            factKey: keyCtrl.text.trim(),
            factValue: valCtrl.text.trim(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              outcome.superseded != null
                  ? '已修正「${outcome.saved.factKey}」（旧值已归档）'
                  : '已记住「${outcome.saved.factKey}」',
            ),
          ),
        );
    }
    keyCtrl.dispose();
    valCtrl.dispose();
  }

  Future<void> _savePetSoul() async {
    if (_savingSoul) return;
    setState(() => _savingSoul = true);
    try {
      await ref
          .read(petSoulStoreProvider)
          .saveMarkdown(
            markdownContent: _soulController.text,
            changeNote: '用户在灵魂档案页手动修订',
            updatedBy: 'user',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('已保存 PET_SOUL.md 宠物灵魂档案')));
    } finally {
      if (mounted) setState(() => _savingSoul = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final factsAsync = ref.watch(activeUserFactsStreamProvider);
    final episodesAsync = ref.watch(recentEpisodicMemoriesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('记忆本与宠物灵魂'),
        actions: <Widget>[
          IconButton(
            key: const Key('memory_add_fact_btn'),
            tooltip: '新增记忆偏好',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: _openAddFactDialog,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const <Widget>[
            Tab(icon: Icon(Icons.psychology_alt_rounded), text: '关于我 (混合检索)'),
            Tab(icon: Icon(Icons.pets_rounded), text: '宠物档案 (PET_SOUL.md)'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: <Widget>[
          // ── Tab 1: User Memory Universe + Hybrid RAG Explorer ────────────
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: <Widget>[
              TextField(
                key: const Key('memory_hybrid_search_field'),
                controller: _searchController,
                onChanged: _runHybridSearch,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: '混合检索记忆（SQLite FTS5 关键词 + 向量 RRF）…',
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchController.clear();
                            _runHybridSearch('');
                          },
                        )
                      : null,
                ),
              ),
              if (_searching)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_searchController.text.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  '混合检索结果（${_searchHits.length} 条）',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                if (_searchHits.isEmpty)
                  Text('未找到相关记忆片段。', style: TextStyle(color: palette.textMuted))
                else
                  ..._searchHits.map(
                    (HybridMemoryMatch hit) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Icon(
                          hit.kind == 'fact'
                              ? Icons.bookmark_rounded
                              : Icons.history_edu_rounded,
                          color: palette.accentPrimary,
                        ),
                        title: Text(
                          hit.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const SizedBox(height: 4),
                            Text(hit.content),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: <Widget>[
                                if (hit.matchedByFts)
                                  const _TinyTag(label: 'FTS5 关键词命中'),
                                if (hit.matchedByVector)
                                  const _TinyTag(label: '语义向量命中'),
                                _TinyTag(
                                  label:
                                      'RRF ${hit.rrfScore.toStringAsFixed(4)}',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const Divider(height: 28),
              ],
              const SizedBox(height: 14),
              Text(
                '持续更新的用户偏好与画像',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              factsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (Object err, StackTrace _) => Text('加载失败：$err'),
                data: (List<UserFact> facts) {
                  if (facts.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          '还没有记录到用户偏好。和宠物聊天或点击右上角“+”添加，后续偏好改变时会自动修正旧记忆。',
                          style: TextStyle(color: palette.textSecondary),
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: facts.map((UserFact fact) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: IconButton(
                            tooltip: fact.pinned ? '取消置顶' : '置顶核心记忆',
                            icon: Icon(
                              fact.pinned
                                  ? Icons.push_pin_rounded
                                  : Icons.push_pin_outlined,
                              color: fact.pinned
                                  ? palette.accentWarm
                                  : palette.textMuted,
                            ),
                            onPressed: () => ref
                                .read(appDatabaseProvider)
                                .setUserFactPinned(fact.id, !fact.pinned),
                          ),
                          title: Text(
                            fact.factKey,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${fact.factValue}\n分类：${fact.category}',
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            tooltip: '忘记这条',
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: palette.textMuted,
                            ),
                            onPressed: () => ref
                                .read(appDatabaseProvider)
                                .softDeleteUserFact(fact.id),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 18),
              Text(
                '已入库的对话情景摘要',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              episodesAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (Object err, StackTrace _) => Text('加载失败：$err'),
                data: (List<EpisodicMemory> eps) {
                  if (eps.isEmpty) {
                    return Text(
                      '每次对话结束后会自动沉淀浓缩摘要并建立本地混合检索索引。',
                      style: TextStyle(fontSize: 13, color: palette.textMuted),
                    );
                  }
                  return Column(
                    children: eps.take(12).map((EpisodicMemory ep) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            '${ep.dateKey}${ep.emotionTag.isNotEmpty ? " · ${ep.emotionTag}" : ""}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(ep.summary),
                          trailing: ep.embeddingDim > 0
                              ? const _TinyTag(label: 'FTS5+Vec')
                              : const _TinyTag(label: 'FTS5'),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),

          // ── Tab 2: Editable PET_SOUL.md Persona File ─────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '这里维护虚拟宠物自身的性格底色、喜好与你给它定下的规矩（PET_SOUL.md）。对话中你也可以直接口头要求它修改。',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: _soulLoaded
                      ? TextField(
                          key: const Key('pet_soul_markdown_field'),
                          controller: _soulController,
                          maxLines: null,
                          expands: true,
                          textAlignVertical: TextAlignVertical.top,
                          style: const TextStyle(fontSize: 13.5, height: 1.55),
                          decoration: const InputDecoration(
                            hintText: '# Nook 宠物灵魂档案...',
                          ),
                        )
                      : const Center(child: CircularProgressIndicator()),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('pet_soul_save_btn'),
                    onPressed: _savingSoul ? null : _savePetSoul,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(_savingSoul ? '保存中…' : '保存宠物灵魂档案'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TinyTag extends StatelessWidget {
  const _TinyTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: palette.accentPrimary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: palette.accentPrimary,
        ),
      ),
    );
  }
}
