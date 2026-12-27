import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../core/notes/daily_note_generator.dart';
import '../../domain/models/avatar_models.dart';
import '../../storage/app_database.dart';
import '../providers/app_providers.dart';
import '../theme/nook_theme.dart';
import '../widgets/markdown_note_view.dart';
import 'settings_page.dart';

/// Page 2: Skeuomorphic Physical Notebook Daily Notes.
/// Features stacked ruled cotton paper, twin-wire spiral rings, bookmark ribbon,
/// index tabs, interactive checkboxes, manual entry, editing, deletion, search,
/// custom style authoring, and one-tap LLM rewrite.
class DailyNotesPage extends ConsumerStatefulWidget {
  const DailyNotesPage({super.key});

  @override
  ConsumerState<DailyNotesPage> createState() => _DailyNotesPageState();
}

class _DailyNotesPageState extends ConsumerState<DailyNotesPage> {
  final TextEditingController _searchController = TextEditingController();
  final Uuid _uuid = const Uuid();
  bool _isGenerating = false;
  String? _selectedDateFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatChineseWeekday(String dateKey) {
    try {
      final date = DateTime.parse(dateKey);
      const weekdays = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
      return weekdays[date.weekday - 1];
    } catch (_) {
      return '';
    }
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
      final msg = '$e'
          .replaceFirst(RegExp(r'^(Bad state:\s*|Exception:\s*)+'), '')
          .trim();
      final missingKey = msg.contains('尚未配置') || msg.contains('API Key');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('生成失败：$msg'),
          action: missingKey
              ? SnackBarAction(
                  label: '去设置',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsPage(),
                      ),
                    );
                  },
                )
              : null,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  Future<void> _openManualCreateDialog() async {
    final result = await showDialog<({String title, String body})>(
      context: context,
      builder: (BuildContext dialogContext) => const _NoteEditorDialog(
        dialogTitle: '手写记事',
        titleFieldKey: Key('manual_note_title_field'),
        bodyFieldKey: Key('manual_note_body_field'),
        saveButtonKey: Key('manual_note_save_btn'),
        saveLabel: '写入本子',
        titleHint: '例如：午后灵感随笔',
        bodyLabel: '正文（支持 Markdown 与 - [ ] 待办）',
        bodyHint: '记录此刻想法，或写下 `- [ ] 明天买咖啡豆`…',
        bodyMaxLines: 8,
      ),
    );

    if (result != null && (result.title.isNotEmpty || result.body.isNotEmpty)) {
      final settings = ref.read(settingsControllerProvider);
      final stage = ref.read(stageControllerProvider);
      final today = DailyNoteGenerator.todayDateKey();
      final body = result.body.isEmpty ? result.title : result.body;
      final title = result.title.isEmpty ? '$today 手记' : result.title;
      final compact = body
          .replaceAll(RegExp(r'[#>*`\-]+'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final summary = compact.length > 110
          ? '${compact.substring(0, 110)}…'
          : compact;

      await ref
          .read(appDatabaseProvider)
          .upsertDailyNote(
            id: _uuid.v4(),
            dateKey: today,
            styleId: settings.defaultNoteStyleId,
            avatarType: stage.activeAvatar.id,
            title: title,
            contentMarkdown: body,
            summaryShort: summary,
            isEditedByUser: true,
            updatedAt: DateTime.now(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('已写入记事本：《$title》')));
      }
    }
  }

  Future<void> _openEditDialog(DailyNote note) async {
    final result = await showDialog<({String title, String body})>(
      context: context,
      builder: (BuildContext dialogContext) => _NoteEditorDialog(
        dialogTitle: '编辑 ${note.dateKey} 记事',
        initialTitle: note.title,
        initialBody: note.contentMarkdown,
        titleFieldKey: const Key('edit_note_title_field'),
        bodyFieldKey: const Key('edit_note_body_field'),
        saveButtonKey: const Key('edit_note_save_btn'),
        saveLabel: '保存修改',
        bodyLabel: 'Markdown 正文',
        bodyMaxLines: 10,
      ),
    );
    if (result != null) {
      await ref
          .read(appDatabaseProvider)
          .updateDailyNoteContent(
            id: note.id,
            title: result.title.isEmpty ? note.title : result.title,
            contentMarkdown: result.body,
          );
    }
  }

  Future<void> _toggleCheckboxLine(
    DailyNote note,
    int lineIndex,
    bool checked,
  ) async {
    final lines = note.contentMarkdown.replaceAll('\r\n', '\n').split('\n');
    if (lineIndex < 0 || lineIndex >= lines.length) return;
    final line = lines[lineIndex];
    if (checked) {
      lines[lineIndex] = line.replaceFirst(RegExp(r'^- \[[ xX]\] '), '- [x] ');
    } else {
      lines[lineIndex] = line.replaceFirst(RegExp(r'^- \[[ xX]\] '), '- [ ] ');
    }
    await ref
        .read(appDatabaseProvider)
        .updateDailyNoteContent(
          id: note.id,
          title: note.title,
          contentMarkdown: lines.join('\n'),
        );
  }

  Future<void> _confirmDeleteNote(DailyNote note) async {
    final palette = context.nookPalette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('撕下并删除这页笔记？'),
          content: Text('确定删除《${note.title}》（${note.dateKey}）吗？此操作无法撤销。'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('保留'),
            ),
            FilledButton(
              key: const Key('confirm_delete_note_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await ref.read(appDatabaseProvider).deleteDailyNote(note.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('已删除《${note.title}》')));
      }
    }
  }

  Future<void> _openCreateCustomStyleDialog() async {
    final result = await showDialog<({String name, String prompt})>(
      context: context,
      builder: (BuildContext dialogContext) => const _CustomStyleDialog(),
    );

    if (result != null && result.name.isNotEmpty && result.prompt.isNotEmpty) {
      final newId = 'custom_${_uuid.v4().substring(0, 8)}';
      await ref
          .read(appDatabaseProvider)
          .upsertCustomStyle(
            id: newId,
            name: result.name,
            systemPrompt: result.prompt,
          );
    }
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
    final palette = context.nookPalette;
    final notesAsync = ref.watch(dailyNotesStreamProvider);
    final stylesAsync = ref.watch(noteStylesStreamProvider);
    final styles = stylesAsync.value ?? const <NoteStyle>[];
    final styleNames = <String, String>{for (final s in styles) s.id: s.name};
    final noteConfig = ref
        .watch(settingsControllerProvider)
        .effectiveNoteConfig;

    return Scaffold(
      backgroundColor: palette.notebookDeskBg,
      appBar: AppBar(
        backgroundColor: palette.notebookDeskBg,
        foregroundColor: palette.notebookInk,
        title: Text(
          '每日笔记',
          style: TextStyle(
            color: palette.notebookInk,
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
                backgroundColor: palette.notebookLeatherSpine,
                foregroundColor: const Color(0xFFFFF8EE),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _isGenerating
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFFFFF8EE),
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 16),
              label: Text(
                _isGenerating ? '整理中…' : '生成今日小结',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // ── Active Model Badge + Manual Write Bar ─────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: palette.notebookPaperAlt,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.notebookRuledLine),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.edit_note_rounded,
                          size: 16,
                          color: palette.notebookStampAccent,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${noteConfig.descriptor.shortName} · ${noteConfig.llmModel}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.notebookInkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  key: const Key('notes_manual_create_btn'),
                  onPressed: _openManualCreateDialog,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.notebookInk,
                    backgroundColor: palette.notebookPaper,
                    side: BorderSide(color: palette.notebookRuledLine),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text(
                    '手写记事',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Offline Full-Text Paper Search Bar ────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              key: const Key('notes_search_field'),
              controller: _searchController,
              style: TextStyle(color: palette.notebookInk, fontSize: 14),
              onChanged: (String value) {
                setState(() {});
                ref.read(noteSearchQueryProvider.notifier).setQuery(value);
              },
              decoration: InputDecoration(
                hintText: '翻找标题、正文或日期（离线可用）',
                hintStyle: TextStyle(
                  color: palette.notebookInkMuted,
                  fontSize: 13.5,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: palette.notebookInkMuted,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        key: const Key('notes_search_clear_btn'),
                        icon: Icon(
                          Icons.close_rounded,
                          color: palette.notebookInkMuted,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                          ref
                              .read(noteSearchQueryProvider.notifier)
                              .setQuery('');
                        },
                      )
                    : null,
                fillColor: palette.notebookPaper,
                filled: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: palette.notebookRuledLine),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: palette.notebookRuledLine),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: palette.notebookStampAccent,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),

          // ── Notebook Index Tabs & Ruled Pages ─────────────────────────────
          Expanded(
            child: notesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (Object err, StackTrace _) => Center(
                child: Text(
                  '翻开记事本失败：$err',
                  style: TextStyle(color: palette.notebookInk),
                ),
              ),
              data: (List<DailyNote> allNotes) {
                final dateKeys = allNotes
                    .map((n) => n.dateKey)
                    .toSet()
                    .toList();
                final effectiveDateFilter =
                    _selectedDateFilter != null &&
                        dateKeys.contains(_selectedDateFilter)
                    ? _selectedDateFilter
                    : null;
                final visibleNotes = effectiveDateFilter == null
                    ? allNotes
                    : allNotes
                          .where((n) => n.dateKey == effectiveDateFilter)
                          .toList();

                if (allNotes.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(30, 28, 22, 28),
                        decoration: BoxDecoration(
                          color: palette.notebookPaper,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: palette.notebookRuledLine),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: palette.notebookShadow,
                              blurRadius: 16,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 66,
                              height: 66,
                              decoration: BoxDecoration(
                                color: palette.notebookStampAccent.withValues(
                                  alpha: 0.16,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Icon(
                                Icons.menu_book_rounded,
                                size: 34,
                                color: palette.notebookStampAccent,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _searchController.text.trim().isNotEmpty
                                  ? '没有找到匹配的记事'
                                  : '这本记事本还是空白的',
                              style: TextStyle(
                                color: palette.notebookInk,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _searchController.text.trim().isNotEmpty
                                  ? '换个关键词试试，或清空搜索查看全部页面。'
                                  : '和伙伴聊完天点「生成今日小结」，或者直接点「手写记事」写下你的第一页。',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: palette.notebookInkSecondary,
                                height: 1.6,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return Column(
                  children: <Widget>[
                    // Physical protruding index tabs
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: <Widget>[
                          _NotebookIndexTab(
                            label: '全部 (${allNotes.length})',
                            selected: effectiveDateFilter == null,
                            onTap: () =>
                                setState(() => _selectedDateFilter = null),
                          ),
                          ...dateKeys.map(
                            (String dateKey) => Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _NotebookIndexTab(
                                label: dateKey,
                                selected: effectiveDateFilter == dateKey,
                                onTap: () => setState(
                                  () => _selectedDateFilter = dateKey,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                        itemCount: visibleNotes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 22),
                        itemBuilder: (BuildContext context, int index) {
                          final note = visibleNotes[index];
                          final avatar = AvatarSkinType.fromId(note.avatarType);
                          return _SkeuomorphicNotebookPageCard(
                            note: note,
                            weekday: _formatChineseWeekday(note.dateKey),
                            avatar: avatar,
                            styleName: styleNames[note.styleId] ?? note.styleId,
                            allStyles: styles,
                            isGenerating: _isGenerating,
                            onToggleCheckbox: (int lineIdx, bool checked) =>
                                _toggleCheckboxLine(note, lineIdx, checked),
                            onSwitchStyle: (String styleId) => _generateNote(
                              dateKey: note.dateKey,
                              styleId: styleId,
                            ),
                            onAddCustomStyle: _openCreateCustomStyleDialog,
                            onEdit: () => _openEditDialog(note),
                            onShare: () => _shareSingleNote(note),
                            onDelete: () => _confirmDeleteNote(note),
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

class _NotebookIndexTab extends StatelessWidget {
  const _NotebookIndexTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(10),
        bottom: Radius.circular(4),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? palette.notebookLeatherSpine
              : palette.notebookPaperAlt,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(10),
            bottom: Radius.circular(4),
          ),
          border: Border.all(
            color: selected
                ? palette.notebookLeatherSpine
                : palette.notebookRuledLine,
          ),
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: palette.notebookShadow.withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? const Color(0xFFFFF8EE)
                : palette.notebookInkSecondary,
          ),
        ),
      ),
    );
  }
}

class _SkeuomorphicNotebookPageCard extends StatelessWidget {
  const _SkeuomorphicNotebookPageCard({
    required this.note,
    required this.weekday,
    required this.avatar,
    required this.styleName,
    required this.allStyles,
    required this.isGenerating,
    required this.onToggleCheckbox,
    required this.onSwitchStyle,
    required this.onAddCustomStyle,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final DailyNote note;
  final String weekday;
  final AvatarSkinType avatar;
  final String styleName;
  final List<NoteStyle> allStyles;
  final bool isGenerating;
  final void Function(int lineIndex, bool checked) onToggleCheckbox;
  final ValueChanged<String> onSwitchStyle;
  final VoidCallback onAddCustomStyle;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final wordCount = note.contentMarkdown
        .replaceAll(RegExp(r'\s+'), '')
        .length;
    final updatedStr = DateFormat('HH:mm').format(note.updatedAt);

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        // Stacked lower paper sheet edge for physical thickness
        Positioned(
          left: 8,
          right: -3,
          top: 6,
          bottom: -5,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.notebookPaperAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.notebookRuledLine),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: palette.notebookShadow,
                  blurRadius: 14,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
          ),
        ),

        // Main ruled spiral-bound notebook page
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: CustomPaint(
            painter: _NotebookPagePainter(
              paperColor: palette.notebookPaper,
              ruledLineColor: palette.notebookRuledLine,
              marginLineColor: palette.notebookMarginLine,
              ringColor: palette.notebookRingMetal,
              holeColor: palette.notebookDeskBg,
              borderColor: palette.notebookRuledLine,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(48, 18, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // Stamp header row
                  Padding(
                    padding: const EdgeInsets.only(right: 26),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.notebookPaperAlt,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: palette.notebookStampAccent.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                avatar == AvatarSkinType.aura
                                    ? Icons.blur_on_rounded
                                    : Icons.pets_rounded,
                                size: 13,
                                color: palette.notebookStampAccent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${note.dateKey}${weekday.isNotEmpty ? " $weekday" : ""}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.notebookInkSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          avatar.displayName,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: palette.notebookInkMuted,
                          ),
                        ),
                        if (note.isEditedByUser)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.accentPrimary.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '已手写/编辑',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: palette.accentPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Title
                  Text(
                    note.title,
                    style: TextStyle(
                      color: palette.notebookInk,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.32,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 1.4,
                    width: 68,
                    color: palette.notebookStampAccent.withValues(alpha: 0.65),
                  ),
                  const SizedBox(height: 12),

                  // Interactive Markdown body
                  MarkdownNoteView(
                    markdown: note.contentMarkdown,
                    inkColor: palette.notebookInk,
                    mutedColor: palette.notebookInkSecondary,
                    onToggleCheckbox: onToggleCheckbox,
                  ),
                  const SizedBox(height: 14),
                  Divider(height: 1, color: palette.notebookRuledLine),
                  const SizedBox(height: 8),

                  // Footer meta + edit/share/delete controls
                  Row(
                    children: <Widget>[
                      Text(
                        '$wordCount 字 · 更新 $updatedStr',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.notebookInkMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        key: Key('note_edit_btn_${note.id}'),
                        onPressed: onEdit,
                        tooltip: '编辑笔记',
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: palette.notebookInkSecondary,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        key: Key('note_share_btn_${note.id}'),
                        onPressed: onShare,
                        tooltip: '导出分享',
                        icon: Icon(
                          Icons.ios_share_rounded,
                          size: 18,
                          color: palette.notebookInkSecondary,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        key: Key('note_delete_btn_${note.id}'),
                        onPressed: onDelete,
                        tooltip: '删除笔记',
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: palette.danger,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Inline style switcher capsule strip
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        Text(
                          '换文风重写：',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.notebookInkMuted,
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
                                      ? const Color(0xFFFFF8EE)
                                      : palette.notebookInk,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              backgroundColor: active
                                  ? palette.notebookLeatherSpine
                                  : palette.notebookPaperAlt,
                              side: BorderSide(
                                color: active
                                    ? palette.notebookLeatherSpine
                                    : palette.notebookRuledLine,
                              ),
                              onPressed: isGenerating
                                  ? null
                                  : () => onSwitchStyle(style.id),
                            ),
                          );
                        }),
                        ActionChip(
                          key: const Key('notes_add_style_btn'),
                          label: Text(
                            '+ 自定义',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.notebookStampAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          backgroundColor: palette.notebookPaper,
                          side: BorderSide(
                            color: palette.notebookStampAccent.withValues(
                              alpha: 0.45,
                            ),
                          ),
                          onPressed: onAddCustomStyle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Crimson bookmark ribbon hanging from top-right edge
        Positioned(
          top: -3,
          right: 18,
          child: CustomPaint(
            size: const Size(16, 30),
            painter: _BookmarkRibbonPainter(color: palette.notebookBookmarkRed),
          ),
        ),
      ],
    );
  }
}

class _NotebookPagePainter extends CustomPainter {
  _NotebookPagePainter({
    required this.paperColor,
    required this.ruledLineColor,
    required this.marginLineColor,
    required this.ringColor,
    required this.holeColor,
    required this.borderColor,
  });

  final Color paperColor;
  final Color ruledLineColor;
  final Color marginLineColor;
  final Color ringColor;
  final Color holeColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paperPaint = Paint()..color = paperColor;
    canvas.drawRect(rect, paperPaint);

    // Horizontal ruled writing lines
    final rulePaint = Paint()
      ..color = ruledLineColor
      ..strokeWidth = 0.8;
    const lineSpacing = 28.0;
    for (var y = 56.0; y < size.height - 16; y += lineSpacing) {
      canvas.drawLine(Offset(38, y), Offset(size.width - 12, y), rulePaint);
    }

    // Vertical left margin rule
    final marginPaint = Paint()
      ..color = marginLineColor
      ..strokeWidth = 1.2;
    canvas.drawLine(const Offset(36, 0), Offset(36, size.height), marginPaint);

    // Punched binder holes + metallic twin-wire spiral rings
    final holePaint = Paint()..color = holeColor;
    final ringPaint = Paint()
      ..color = ringColor
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const ringSpacing = 44.0;
    for (var y = 26.0; y < size.height - 18; y += ringSpacing) {
      // Punched hole shadow
      canvas.drawCircle(Offset(21, y), 5.2, holePaint);
      // Spiral wire loop
      final path = Path()
        ..moveTo(-2, y - 3)
        ..quadraticBezierTo(12, y - 8, 22, y - 2);
      canvas.drawPath(path, ringPaint);
      final pathBottom = Path()
        ..moveTo(-2, y + 3)
        ..quadraticBezierTo(12, y + 8, 22, y + 2);
      canvas.drawPath(pathBottom, ringPaint);
    }

    // Outer page border
    final borderPaint = Paint()
      ..color = borderColor
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.5), const Radius.circular(14)),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _NotebookPagePainter oldDelegate) {
    return oldDelegate.paperColor != paperColor ||
        oldDelegate.ruledLineColor != ruledLineColor ||
        oldDelegate.marginLineColor != marginLineColor ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.holeColor != holeColor ||
        oldDelegate.borderColor != borderColor;
  }
}

class _BookmarkRibbonPainter extends CustomPainter {
  _BookmarkRibbonPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height - 7)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _BookmarkRibbonPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _NoteEditorDialog extends StatefulWidget {
  const _NoteEditorDialog({
    required this.dialogTitle,
    required this.titleFieldKey,
    required this.bodyFieldKey,
    required this.saveButtonKey,
    required this.saveLabel,
    required this.bodyLabel,
    this.initialTitle = '',
    this.initialBody = '',
    this.titleHint,
    this.bodyHint,
    this.bodyMaxLines = 8,
  });

  final String dialogTitle;
  final Key titleFieldKey;
  final Key bodyFieldKey;
  final Key saveButtonKey;
  final String saveLabel;
  final String bodyLabel;
  final String initialTitle;
  final String initialBody;
  final String? titleHint;
  final String? bodyHint;
  final int bodyMaxLines;

  @override
  State<_NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends State<_NoteEditorDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _bodyCtrl = TextEditingController(text: widget.initialBody);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.dialogTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                key: widget.titleFieldKey,
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: '标题',
                  hintText: widget.titleHint,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: widget.bodyFieldKey,
                controller: _bodyCtrl,
                maxLines: widget.bodyMaxLines,
                decoration: InputDecoration(
                  labelText: widget.bodyLabel,
                  alignLabelWithHint: true,
                  hintText: widget.bodyHint,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: widget.saveButtonKey,
          onPressed: () =>
              Navigator.of(context)
                  .pop((title: _titleCtrl.text.trim(), body: _bodyCtrl.text)),
          child: Text(widget.saveLabel),
        ),
      ],
    );
  }
}

class _CustomStyleDialog extends StatefulWidget {
  const _CustomStyleDialog();

  @override
  State<_CustomStyleDialog> createState() => _CustomStyleDialogState();
}

class _CustomStyleDialogState extends State<_CustomStyleDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _promptCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _promptCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('新建自定义笔记文风'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              key: const Key('custom_style_name_field'),
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: '文风名称',
                hintText: '如：复盘教练 / 晚安诗笺',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('custom_style_prompt_field'),
              controller: _promptCtrl,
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('custom_style_save_btn'),
          onPressed: () => Navigator.of(
            context,
          ).pop((name: _nameCtrl.text.trim(), prompt: _promptCtrl.text.trim())),
          child: const Text('保存文风'),
        ),
      ],
    );
  }
}
