import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../core/notes/daily_note_generator.dart';
import '../../domain/models/avatar_models.dart';
import '../../storage/app_database.dart';
import '../providers/app_providers.dart';
import '../theme/nook_theme.dart';
import '../widgets/markdown_note_view.dart';

/// Page 2: Editorial Daily Conversation Notes (`docs/03-ui-ux-design.md` §3).
/// Works 100% offline for browsing, full-text search, style switching, editing, and export.
class DailyNotesPage extends ConsumerStatefulWidget {
  const DailyNotesPage({super.key});

  @override
  ConsumerState<DailyNotesPage> createState() => _DailyNotesPageState();
}

class _DailyNotesPageState extends ConsumerState<DailyNotesPage> {
  final TextEditingController _searchController = TextEditingController();
  bool _isGenerating = false;
  String? _selectedDateFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _generateNote({String? dateKey, String? styleId}) async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);
    try {
      final settings = ref.read(settingsControllerProvider);
      final stage = ref.read(stageControllerProvider);
      final targetDate = dateKey ?? DailyNoteGenerator.todayDateKey();
      final targetStyle = styleId ?? settings.defaultNoteStyleId;

      final result = await ref
          .read(dailyNoteGeneratorProvider)
          .generateForDate(
            dateKey: targetDate,
            styleId: targetStyle,
            avatarType: stage.activeAvatar,
            config: settings.effectiveNoteConfig,
            enablePromptCaching: settings.enablePromptCaching,
          );
      if (result.cacheMetrics != null) {
        ref
            .read(lastCacheMetricsProvider.notifier)
            .record(result.cacheMetrics!);
      }
      if (!mounted) return;
      final cacheHint = result.cacheMetrics != null
          ? '\n${result.cacheMetrics!.toReadableSummary()}'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '已通过 ${result.providerDisplayName} 生成《${result.title}》$cacheHint',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('生成失败：$e')));
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  Future<void> _openEditDialog(DailyNote note) async {
    final titleCtrl = TextEditingController(text: note.title);
    final bodyCtrl = TextEditingController(text: note.contentMarkdown);
    final saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: NookColors.surfaceCard,
          title: Text('编辑 ${note.dateKey} 笔记'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: '标题'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: bodyCtrl,
                    maxLines: 10,
                    decoration: const InputDecoration(
                      labelText: 'Markdown 正文',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('保存修改'),
            ),
          ],
        );
      },
    );
    if (saved == true) {
      await ref
          .read(appDatabaseProvider)
          .updateDailyNoteContent(
            id: note.id,
            title: titleCtrl.text.trim().isEmpty
                ? note.title
                : titleCtrl.text.trim(),
            contentMarkdown: bodyCtrl.text,
          );
    }
    titleCtrl.dispose();
    bodyCtrl.dispose();
  }

  Future<void> _openCreateCustomStyleDialog() async {
    final nameCtrl = TextEditingController();
    final promptCtrl = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: NookColors.surfaceCard,
          title: const Text('新建自定义笔记文风'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: '文风名称',
                    hintText: '如：复盘教练 / 晚安诗笺',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: promptCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: '文风提示词 (System Prompt)',
                    hintText: '描述你希望虚拟形象如何组织每日对话笔记…',
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('保存文风'),
            ),
          ],
        );
      },
    );

    if (created == true &&
        nameCtrl.text.trim().isNotEmpty &&
        promptCtrl.text.trim().isNotEmpty) {
      final newId = 'custom_${const Uuid().v4().substring(0, 8)}';
      await ref
          .read(appDatabaseProvider)
          .upsertCustomStyle(
            id: newId,
            name: nameCtrl.text.trim(),
            systemPrompt: promptCtrl.text.trim(),
          );
    }
    nameCtrl.dispose();
    promptCtrl.dispose();
  }

  Future<void> _shareSingleNote(DailyNote note) async {
    final content =
        '# ${note.dateKey} · ${note.title}\n\n${note.contentMarkdown}';
    await SharePlus.instance.share(
      ShareParams(text: content, subject: 'Omni-Nook 每日笔记 - ${note.dateKey}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notesAsync = ref.watch(dailyNotesStreamProvider);
    final stylesAsync = ref.watch(noteStylesStreamProvider);
    final styles = stylesAsync.value ?? const <NoteStyle>[];
    final styleNames = <String, String>{for (final s in styles) s.id: s.name};

    return Scaffold(
      backgroundColor: NookColors.paperBg,
      appBar: AppBar(
        backgroundColor: NookColors.paperBg,
        foregroundColor: NookColors.paperInk,
        title: const Text(
          '每日笔记',
          style: TextStyle(
            color: NookColors.paperInk,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              key: const Key('notes_generate_today_btn'),
              onPressed: _isGenerating ? null : () => _generateNote(),
              style: FilledButton.styleFrom(
                backgroundColor: NookColors.paperInk,
                foregroundColor: NookColors.paperCard,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              icon: _isGenerating
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: NookColors.paperCard,
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 16),
              label: Text(_isGenerating ? '整理中…' : '生成今日小结'),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // ── Offline Full-Text Search Bar ──────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              key: const Key('notes_search_field'),
              controller: _searchController,
              style: const TextStyle(color: NookColors.paperInk),
              onChanged: (String value) {
                ref.read(noteSearchQueryProvider.notifier).setQuery(value);
              },
              decoration: InputDecoration(
                hintText: '搜索历史笔记标题、正文或日期（离线可用）',
                hintStyle: const TextStyle(color: NookColors.paperMutedInk),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: NookColors.paperMutedInk,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          color: NookColors.paperMutedInk,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          ref
                              .read(noteSearchQueryProvider.notifier)
                              .setQuery('');
                        },
                      )
                    : null,
                fillColor: NookColors.paperCard,
                filled: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: NookColors.paperBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: NookColors.paperBorder),
                ),
              ),
            ),
          ),

          // ── Notes Timeline & Editorial Cards ──────────────────────────────
          Expanded(
            child: notesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (Object err, StackTrace _) => Center(
                child: Text(
                  '加载笔记失败：$err',
                  style: const TextStyle(color: NookColors.paperInk),
                ),
              ),
              data: (List<DailyNote> allNotes) {
                final dateKeys = allNotes
                    .map((n) => n.dateKey)
                    .toSet()
                    .toList();
                final visibleNotes = _selectedDateFilter == null
                    ? allNotes
                    : allNotes
                          .where((n) => n.dateKey == _selectedDateFilter)
                          .toList();

                if (allNotes.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: NookColors.warmAmber.withValues(
                                alpha: 0.18,
                              ),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: const Icon(
                              Icons.menu_book_rounded,
                              size: 34,
                              color: Color(0xFFC27337),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            '还没有每日对话笔记',
                            style: TextStyle(
                              color: NookColors.paperInk,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '在舞台主页和伙伴聊几句，或直接点击上方「生成今日小结」，按你喜欢的文风沉淀一份专属笔记。',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: NookColors.paperMutedInk,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  children: <Widget>[
                    // Date Timeline Filter Strip
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: <Widget>[
                          _DateFilterChip(
                            label: '全部日期 (${allNotes.length})',
                            selected: _selectedDateFilter == null,
                            onTap: () =>
                                setState(() => _selectedDateFilter = null),
                          ),
                          ...dateKeys.map(
                            (String dateKey) => Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _DateFilterChip(
                                label: dateKey,
                                selected: _selectedDateFilter == dateKey,
                                onTap: () => setState(
                                  () => _selectedDateFilter = dateKey,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                        itemCount: visibleNotes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 16),
                        itemBuilder: (BuildContext context, int index) {
                          final note = visibleNotes[index];
                          final avatar = AvatarSkinType.fromId(note.avatarType);
                          return _EditorialNoteCard(
                            note: note,
                            avatar: avatar,
                            styleName: styleNames[note.styleId] ?? note.styleId,
                            allStyles: styles,
                            isGenerating: _isGenerating,
                            onSwitchStyle: (String styleId) => _generateNote(
                              dateKey: note.dateKey,
                              styleId: styleId,
                            ),
                            onAddCustomStyle: _openCreateCustomStyleDialog,
                            onEdit: () => _openEditDialog(note),
                            onShare: () => _shareSingleNote(note),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DateFilterChip extends StatelessWidget {
  const _DateFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? NookColors.paperInk : NookColors.paperCard,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? NookColors.paperInk : NookColors.paperBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? NookColors.paperCard : NookColors.paperMutedInk,
          ),
        ),
      ),
    );
  }
}

class _EditorialNoteCard extends StatelessWidget {
  const _EditorialNoteCard({
    required this.note,
    required this.avatar,
    required this.styleName,
    required this.allStyles,
    required this.isGenerating,
    required this.onSwitchStyle,
    required this.onAddCustomStyle,
    required this.onEdit,
    required this.onShare,
  });

  final DailyNote note;
  final AvatarSkinType avatar;
  final String styleName;
  final List<NoteStyle> allStyles;
  final bool isGenerating;
  final ValueChanged<String> onSwitchStyle;
  final VoidCallback onAddCustomStyle;
  final VoidCallback onEdit;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: NookColors.paperCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: NookColors.paperBorder),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0F3D2F20),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Header metadata + companion seal
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: NookColors.paperBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: NookColors.paperBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      avatar == AvatarSkinType.aura
                          ? Icons.blur_on_rounded
                          : Icons.pets_rounded,
                      size: 13,
                      color: const Color(0xFFC27337),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${note.dateKey} · ${avatar.displayName}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: NookColors.paperMutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (note.isEditedByUser)
                const Text(
                  '已手动微调',
                  style: TextStyle(
                    fontSize: 11,
                    color: NookColors.paperMutedInk,
                  ),
                ),
              const Spacer(),
              IconButton(
                onPressed: onEdit,
                tooltip: '编辑笔记',
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: NookColors.paperMutedInk,
                ),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: onShare,
                tooltip: '导出分享',
                icon: const Icon(
                  Icons.ios_share_rounded,
                  size: 18,
                  color: NookColors.paperMutedInk,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            note.title,
            style: const TextStyle(
              color: NookColors.paperInk,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: onEdit,
            borderRadius: BorderRadius.circular(10),
            child: MarkdownNoteView(markdown: note.contentMarkdown),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: NookColors.paperBorder),
          const SizedBox(height: 12),
          // Inline style switcher capsule bar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                const Text(
                  '换种文风重写：',
                  style: TextStyle(
                    fontSize: 12,
                    color: NookColors.paperMutedInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                ...allStyles.map((NoteStyle style) {
                  final active = style.id == note.styleId;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      key: Key('style_chip_${style.id}'),
                      label: Text(
                        style.name,
                        style: TextStyle(
                          fontSize: 12,
                          color: active
                              ? NookColors.paperCard
                              : NookColors.paperInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: active
                          ? NookColors.paperInk
                          : NookColors.paperBg,
                      side: BorderSide(
                        color: active
                            ? NookColors.paperInk
                            : NookColors.paperBorder,
                      ),
                      onPressed: isGenerating
                          ? null
                          : () => onSwitchStyle(style.id),
                    ),
                  );
                }),
                ActionChip(
                  label: const Text(
                    '+ 自定义',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFFC27337),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: NookColors.paperCard,
                  side: const BorderSide(color: NookColors.paperBorder),
                  onPressed: onAddCustomStyle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
