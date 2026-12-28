import 'dart:convert';
import 'dart:typed_data';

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

/// Page 2: Cute Minimal Flip-Book Diary (`每日手账`).
/// Features realistic 3D page-turn animation across dates, bundled handwriting
/// typography locked precisely onto ruled paper lines, washi tape accents,
/// binder rings, interactive checkboxes, and a bottom style-switcher sheet.
class DailyNotesPage extends ConsumerStatefulWidget {
  const DailyNotesPage({super.key});

  @override
  ConsumerState<DailyNotesPage> createState() => _DailyNotesPageState();
}

class _DailyNotesPageState extends ConsumerState<DailyNotesPage> {
  final TextEditingController _searchController = TextEditingController();
  final PageController _pageController = PageController(viewportFraction: 0.94);
  final Uuid _uuid = const Uuid();
  bool _isGenerating = false;
  int _currentPage = 0;

  @override
  void dispose() {
    _searchController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  String _formatCuteDate(String dateKey) {
    try {
      final date = DateTime.parse(dateKey);
      const weekdays = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
      return '${date.month}月${date.day}日 · ${weekdays[date.weekday - 1]}';
    } catch (_) {
      return dateKey;
    }
  }

  void _goToPage(int index, int total) {
    if (total <= 0 || !_pageController.hasClients) return;
    final target = index.clamp(0, total - 1);
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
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
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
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
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 3),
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
        dialogTitle: '记一页手账',
        titleFieldKey: Key('manual_note_title_field'),
        bodyFieldKey: Key('manual_note_body_field'),
        saveButtonKey: Key('manual_note_save_btn'),
        saveLabel: '写进手账',
        titleHint: '例如：午后阳光与咖啡',
        bodyLabel: '正文（支持 Markdown 与 - [ ] 待办）',
        bodyHint: '写下今天的心情，或 `- [ ] 明天早起散步`…',
        bodyMaxLines: 8,
      ),
    );

    if (result != null && (result.title.isNotEmpty || result.body.isNotEmpty)) {
      final settings = ref.read(settingsControllerProvider);
      final stage = ref.read(stageControllerProvider);
      final today = DailyNoteGenerator.todayDateKey();
      final body = result.body.isEmpty ? result.title : result.body;
      final title = result.title.isEmpty ? '$today 小记' : result.title;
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
        _goToPage(0, 1);
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('已写进手账：《$title》'),
            ),
          );
      }
    }
  }

  Future<void> _openEditDialog(DailyNote note) async {
    final result = await showDialog<({String title, String body})>(
      context: context,
      builder: (BuildContext dialogContext) => _NoteEditorDialog(
        dialogTitle: '编辑 ${note.dateKey} 这一页',
        initialTitle: note.title,
        initialBody: note.contentMarkdown,
        titleFieldKey: const Key('edit_note_title_field'),
        bodyFieldKey: const Key('edit_note_body_field'),
        saveButtonKey: const Key('edit_note_save_btn'),
        saveLabel: '保存修改',
        bodyLabel: '正文',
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
          title: const Text('轻轻撕下这一页？'),
          content: Text('确定删除《${note.title}》（${note.dateKey}）吗？此操作无法撤销。'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('留着'),
            ),
            FilledButton(
              key: const Key('confirm_delete_note_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('撕下删除'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await ref.read(appDatabaseProvider).deleteDailyNote(note.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('已删除《${note.title}》'),
            ),
          );
      }
    }
  }

  Future<void> _openStyleSheet(DailyNote note, List<NoteStyle> styles) async {
    final noteConfig = ref.read(settingsControllerProvider).effectiveNoteConfig;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        final palette = sheetContext.nookPalette;
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          decoration: BoxDecoration(
            color: palette.notebookPaper,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: palette.notebookRuledLine),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.notebookRuledLine,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '换个手账文风重写这一页',
                  style: TextStyle(
                    fontFamily: kNotebookHandwritingFont,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: palette.notebookInk,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '当前整理引擎：${noteConfig.descriptor.shortName} · ${noteConfig.llmModel}',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.notebookInkMuted,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ...styles.map((NoteStyle style) {
                      final active = style.id == note.styleId;
                      return ActionChip(
                        key: Key('style_chip_${style.id}'),
                        label: Text(
                          style.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: active
                                ? const Color(0xFFFFF8EE)
                                : palette.notebookInk,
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
                        onPressed: _isGenerating
                            ? null
                            : () {
                                Navigator.of(sheetContext).pop();
                                _generateNote(
                                  dateKey: note.dateKey,
                                  styleId: style.id,
                                );
                              },
                      );
                    }),
                    ActionChip(
                      key: const Key('notes_add_style_btn'),
                      label: Text(
                        '+ 自定义文风',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: palette.notebookStampAccent,
                        ),
                      ),
                      backgroundColor: palette.notebookPaper,
                      side: BorderSide(
                        color: palette.notebookStampAccent.withValues(
                          alpha: 0.5,
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _openCreateCustomStyleDialog();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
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
      ShareParams(text: content, subject: 'Omni-Nook 每日手账 - ${note.dateKey}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final notesAsync = ref.watch(dailyNotesStreamProvider);
    final stylesAsync = ref.watch(noteStylesStreamProvider);
    final styles = stylesAsync.value ?? const <NoteStyle>[];
    final styleNames = <String, String>{for (final s in styles) s.id: s.name};

    return Scaffold(
      backgroundColor: palette.notebookDeskBg,
      appBar: AppBar(
        backgroundColor: palette.notebookDeskBg,
        foregroundColor: palette.notebookInk,
        title: Text(
          '每日手账',
          style: TextStyle(
            fontFamily: kNotebookHandwritingFont,
            fontSize: 22,
            color: palette.notebookInk,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('notes_manual_create_btn'),
            tooltip: '记一页',
            onPressed: _openManualCreateDialog,
            icon: Icon(
              Icons.edit_note_rounded,
              color: palette.notebookInk,
              size: 26,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              key: const Key('notes_generate_today_btn'),
              onPressed: _isGenerating ? null : () => _generateNote(),
              style: FilledButton.styleFrom(
                backgroundColor: palette.notebookLeatherSpine,
                foregroundColor: const Color(0xFFFFF9F0),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 34),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              icon: _isGenerating
                  ? const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFFFFF9F0),
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 15),
              label: Text(
                _isGenerating ? '整理中…' : '生成今日小结',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            // Lightweight compact rounded search field
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
              child: SizedBox(
                height: 38,
                child: TextField(
                  key: const Key('notes_search_field'),
                  controller: _searchController,
                  style: TextStyle(color: palette.notebookInk, fontSize: 13.5),
                  onChanged: (String value) {
                    setState(() => _currentPage = 0);
                    if (_pageController.hasClients) {
                      _pageController.jumpToPage(0);
                    }
                    ref.read(noteSearchQueryProvider.notifier).setQuery(value);
                  },
                  decoration: InputDecoration(
                    hintText: '翻找标题、正文或日期…',
                    hintStyle: TextStyle(
                      color: palette.notebookInkMuted,
                      fontSize: 13,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: palette.notebookInkMuted,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            key: const Key('notes_search_clear_btn'),
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: palette.notebookInkMuted,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _currentPage = 0);
                              if (_pageController.hasClients) {
                                _pageController.jumpToPage(0);
                              }
                              ref
                                  .read(noteSearchQueryProvider.notifier)
                                  .setQuery('');
                            },
                          )
                        : null,
                    fillColor: palette.notebookPaper.withValues(alpha: 0.9),
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(99),
                      borderSide: BorderSide(color: palette.notebookRuledLine),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(99),
                      borderSide: BorderSide(color: palette.notebookRuledLine),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(99),
                      borderSide: BorderSide(
                        color: palette.notebookStampAccent,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Full-viewport cute 3D flip-book notebook
            Expanded(
              child: notesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (Object err, StackTrace _) => Center(
                  child: Text(
                    '翻开手账失败：$err',
                    style: TextStyle(color: palette.notebookInk),
                  ),
                ),
                data: (List<DailyNote> notes) {
                  if (notes.isEmpty) {
                    return _EmptyCutePage(
                      isSearching: _searchController.text.trim().isNotEmpty,
                      onGenerate: () => _generateNote(),
                      onManualCreate: _openManualCreateDialog,
                    );
                  }

                  final safePage = _currentPage.clamp(0, notes.length - 1);
                  return PageView.builder(
                    key: const Key('notes_page_view'),
                    controller: _pageController,
                    itemCount: notes.length,
                    onPageChanged: (int idx) {
                      setState(() => _currentPage = idx);
                    },
                    itemBuilder: (BuildContext context, int index) {
                      final note = notes[index];
                      final avatar = AvatarSkinType.fromId(note.avatarType);
                      return KeyedSubtree(
                        key: ValueKey<String>(note.id),
                        child: AnimatedBuilder(
                          animation: _pageController,
                          builder: (BuildContext context, Widget? child) {
                            double pageOffset = (index - safePage).toDouble();
                            if (_pageController.hasClients &&
                                _pageController.position.haveDimensions) {
                              pageOffset =
                                  (_pageController.page ??
                                      safePage.toDouble()) -
                                  index;
                            }
                            final clamped = pageOffset.clamp(-1.0, 1.0);
                            final angle = clamped * 0.34;
                            final scale = 1.0 - (clamped.abs() * 0.04);
                            final transform = Matrix4.identity()
                              ..setEntry(3, 2, 0.0014)
                              ..scaleByDouble(scale, scale, 1.0, 1.0)
                              ..rotateY(angle);
                            return Transform(
                              alignment: clamped >= 0
                                  ? Alignment.centerLeft
                                  : Alignment.centerRight,
                              transform: transform,
                              child: Stack(
                                children: <Widget>[
                                  child!,
                                  if (clamped.abs() > 0.01)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: Container(
                                          margin: const EdgeInsets.fromLTRB(
                                            6,
                                            12,
                                            6,
                                            20,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            gradient: LinearGradient(
                                              begin: clamped >= 0
                                                  ? Alignment.centerLeft
                                                  : Alignment.centerRight,
                                              end: clamped >= 0
                                                  ? Alignment.centerRight
                                                  : Alignment.centerLeft,
                                              colors: <Color>[
                                                Colors.black.withValues(
                                                  alpha: (clamped.abs() * 0.14)
                                                      .clamp(0.0, 0.18),
                                                ),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 12, 6, 20),
                            child: _CuteFlipDiarySheet(
                              note: note,
                              cuteDate: _formatCuteDate(note.dateKey),
                              avatar: avatar,
                              styleName: styleNames[note.styleId] ?? '手记',
                              pageIndex: index,
                              totalPages: notes.length,
                              onPrevPage: index > 0
                                  ? () => _goToPage(index - 1, notes.length)
                                  : null,
                              onNextPage: index < notes.length - 1
                                  ? () => _goToPage(index + 1, notes.length)
                                  : null,
                              onToggleCheckbox: (int lineIdx, bool checked) =>
                                  _toggleCheckboxLine(note, lineIdx, checked),
                              onOpenStyleSheet: () =>
                                  _openStyleSheet(note, styles),
                              onEdit: () => _openEditDialog(note),
                              onShare: () => _shareSingleNote(note),
                              onDelete: () => _confirmDeleteNote(note),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CuteFlipDiarySheet extends StatelessWidget {
  const _CuteFlipDiarySheet({
    required this.note,
    required this.cuteDate,
    required this.avatar,
    required this.styleName,
    required this.pageIndex,
    required this.totalPages,
    required this.onPrevPage,
    required this.onNextPage,
    required this.onToggleCheckbox,
    required this.onOpenStyleSheet,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final DailyNote note;
  final String cuteDate;
  final AvatarSkinType avatar;
  final String styleName;
  final int pageIndex;
  final int totalPages;
  final VoidCallback? onPrevPage;
  final VoidCallback? onNextPage;
  final void Function(int lineIndex, bool checked) onToggleCheckbox;
  final VoidCallback onOpenStyleSheet;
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
        // Soft stacked paper edge behind the active sheet
        Positioned(
          left: 8,
          right: -2,
          top: 5,
          bottom: -4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.notebookPaperAlt,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.notebookRuledLine),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: palette.notebookShadow,
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
          ),
        ),

        // Main notebook sheet with left binder holes & ruled handwriting canvas
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: CustomPaint(
            painter: _BinderSpinePainter(
              paperColor: palette.notebookPaper,
              marginLineColor: palette.notebookMarginLine,
              ringColor: palette.notebookRingMetal,
              holeColor: palette.notebookDeskBg,
              borderColor: palette.notebookRuledLine,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(44, 24, 18, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // Cute date sticker row
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.notebookPaperAlt,
                          borderRadius: BorderRadius.circular(99),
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
                                  ? Icons.wb_sunny_outlined
                                  : Icons.pets_rounded,
                              size: 13,
                              color: palette.notebookStampAccent,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              cuteDate,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: palette.notebookInkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: palette.notebookBookmarkRed.withValues(
                            alpha: 0.14,
                          ),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          styleName,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: palette.notebookStampAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Handwritten page title
                  Text(
                    note.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: kNotebookHandwritingFont,
                      fontSize: 22,
                      height: 1.25,
                      color: palette.notebookInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Container(
                        width: 54,
                        height: 2,
                        decoration: BoxDecoration(
                          color: palette.notebookBookmarkRed.withValues(
                            alpha: 0.65,
                          ),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$wordCount 字 · $updatedStr',
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.notebookInkMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Scrollable ruled handwriting body + Polaroid Scrapbook Moments
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _ScrapbookMomentsStrip(dateKey: note.dateKey),
                          MarkdownNoteView(
                            markdown: note.contentMarkdown,
                            inkColor: palette.notebookInk,
                            mutedColor: palette.notebookInkSecondary,
                            showRuledLines: true,
                            minRuledLines: 12,
                            onToggleCheckbox: onToggleCheckbox,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 4),
                  Divider(height: 1, color: palette.notebookRuledLine),

                  // Minimal page footer: flip arrows + 4 cute action icons
                  Row(
                    children: <Widget>[
                      IconButton(
                        key: Key('notes_prev_page_btn_$pageIndex'),
                        onPressed: onPrevPage,
                        tooltip: '上一页',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          size: 22,
                          color: onPrevPage != null
                              ? palette.notebookInkSecondary
                              : palette.notebookRuledLine,
                        ),
                      ),
                      Text(
                        '${pageIndex + 1} / $totalPages',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: palette.notebookInkMuted,
                        ),
                      ),
                      IconButton(
                        key: Key('notes_next_page_btn_$pageIndex'),
                        onPressed: onNextPage,
                        tooltip: '下一页',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          size: 22,
                          color: onNextPage != null
                              ? palette.notebookInkSecondary
                              : palette.notebookRuledLine,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        key: Key('note_style_btn_${note.id}'),
                        onPressed: onOpenStyleSheet,
                        tooltip: '换文风',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.palette_outlined,
                          size: 19,
                          color: palette.notebookStampAccent,
                        ),
                      ),
                      IconButton(
                        key: Key('note_edit_btn_${note.id}'),
                        onPressed: onEdit,
                        tooltip: '编辑',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 19,
                          color: palette.notebookInkSecondary,
                        ),
                      ),
                      IconButton(
                        key: Key('note_share_btn_${note.id}'),
                        onPressed: onShare,
                        tooltip: '分享',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.ios_share_rounded,
                          size: 18,
                          color: palette.notebookInkSecondary,
                        ),
                      ),
                      IconButton(
                        key: Key('note_delete_btn_${note.id}'),
                        onPressed: onDelete,
                        tooltip: '删除',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 19,
                          color: palette.danger,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),

        // Cute slanted pastel washi tape sticker at top center
        Positioned(
          top: -9,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Transform.rotate(
                angle: -0.05 * (pageIndex.isEven ? 1 : -1),
                child: Container(
                  width: 82,
                  height: 20,
                  decoration: BoxDecoration(
                    color: palette.notebookBookmarkRed.withValues(alpha: 0.34),
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: palette.notebookBookmarkRed.withValues(alpha: 0.2),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

        // Subtle non-blocking corner curl hint when a next page exists
        if (onNextPage != null)
          Positioned(
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: CustomPaint(
                size: const Size(22, 22),
                painter: _CornerCurlPainter(
                  curlColor: palette.notebookPaperAlt,
                  edgeColor: palette.notebookRuledLine,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyCutePage extends StatelessWidget {
  const _EmptyCutePage({
    required this.isSearching,
    required this.onGenerate,
    required this.onManualCreate,
  });

  final bool isSearching;
  final VoidCallback onGenerate;
  final VoidCallback onManualCreate;

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: CustomPaint(
              painter: _BinderSpinePainter(
                paperColor: palette.notebookPaper,
                marginLineColor: palette.notebookMarginLine,
                ringColor: palette.notebookRingMetal,
                holeColor: palette.notebookDeskBg,
                borderColor: palette.notebookRuledLine,
              ),
              child: SizedBox.expand(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(48, 36, 24, 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        isSearching
                            ? Icons.search_off_rounded
                            : Icons.auto_stories_rounded,
                        size: 44,
                        color: palette.notebookStampAccent,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        isSearching ? '没有翻到这一页呢' : '手账本还是空白的呀',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: kNotebookHandwritingFont,
                          fontSize: 22,
                          color: palette.notebookInk,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isSearching
                            ? '换个关键词试试，或清空搜索看看全部日记。'
                            : '聊完天点「生成今日小结」，\n或者点「记一页」写下此刻的小确幸。',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: kNotebookHandwritingFont,
                          fontSize: 16,
                          height: 1.7,
                          color: palette.notebookInkSecondary,
                        ),
                      ),
                      if (!isSearching) ...<Widget>[
                        const SizedBox(height: 22),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: <Widget>[
                            FilledButton.icon(
                              onPressed: onGenerate,
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.notebookLeatherSpine,
                                foregroundColor: const Color(0xFFFFF9F0),
                              ),
                              icon: const Icon(
                                Icons.auto_awesome_rounded,
                                size: 16,
                              ),
                              label: const Text('生成今日小结'),
                            ),
                            OutlinedButton.icon(
                              onPressed: onManualCreate,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: palette.notebookInk,
                                side: BorderSide(
                                  color: palette.notebookRuledLine,
                                ),
                              ),
                              icon: const Icon(Icons.edit_rounded, size: 16),
                              label: const Text('记一页'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: -9,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Transform.rotate(
                  angle: -0.04,
                  child: Container(
                    width: 82,
                    height: 20,
                    decoration: BoxDecoration(
                      color: palette.notebookBookmarkRed.withValues(
                        alpha: 0.34,
                      ),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BinderSpinePainter extends CustomPainter {
  _BinderSpinePainter({
    required this.paperColor,
    required this.marginLineColor,
    required this.ringColor,
    required this.holeColor,
    required this.borderColor,
  });

  final Color paperColor;
  final Color marginLineColor;
  final Color ringColor;
  final Color holeColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = paperColor);

    // Soft vertical left margin line
    canvas.drawLine(
      const Offset(34, 0),
      Offset(34, size.height),
      Paint()
        ..color = marginLineColor
        ..strokeWidth = 1.2,
    );

    // Cute punched binder holes + rounded twin rings
    final holePaint = Paint()..color = holeColor;
    final ringPaint = Paint()
      ..color = ringColor
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const ringSpacing = 54.0;
    for (var y = 34.0; y < size.height - 26; y += ringSpacing) {
      canvas.drawCircle(Offset(19, y), 5.0, holePaint);
      final topArc = Path()
        ..moveTo(-2, y - 3)
        ..quadraticBezierTo(11, y - 8, 20, y - 2);
      final bottomArc = Path()
        ..moveTo(-2, y + 3)
        ..quadraticBezierTo(11, y + 8, 20, y + 2);
      canvas.drawPath(topArc, ringPaint);
      canvas.drawPath(bottomArc, ringPaint);
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.5), const Radius.circular(20)),
      Paint()
        ..color = borderColor
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _BinderSpinePainter oldDelegate) {
    return oldDelegate.paperColor != paperColor ||
        oldDelegate.marginLineColor != marginLineColor ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.holeColor != holeColor ||
        oldDelegate.borderColor != borderColor;
  }
}

class _CornerCurlPainter extends CustomPainter {
  _CornerCurlPainter({required this.curlColor, required this.edgeColor});

  final Color curlColor;
  final Color edgeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width, 0)
      ..lineTo(0, size.height)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = curlColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawLine(
      Offset(size.width, 0),
      Offset(0, size.height),
      Paint()
        ..color = edgeColor
        ..strokeWidth = 1.1,
    );
    final shadow = Path()
      ..moveTo(size.width, 0)
      ..lineTo(0, size.height)
      ..lineTo(size.width * 0.45, size.height * 0.45)
      ..close();
    canvas.drawPath(
      shadow,
      Paint()..color = Colors.black.withValues(alpha: 0.06),
    );
  }

  @override
  bool shouldRepaint(covariant _CornerCurlPainter oldDelegate) {
    return oldDelegate.curlColor != curlColor ||
        oldDelegate.edgeColor != edgeColor;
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
      title: const Text('新建自定义手账文风'),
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
                hintText: '描述你希望虚拟形象如何组织每日手账…',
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

class _ScrapbookMomentsStrip extends ConsumerWidget {
  const _ScrapbookMomentsStrip({required this.dateKey});

  final String dateKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final momentsAsync = ref.watch(scrapbookMomentsForDateProvider(dateKey));
    final moments = momentsAsync.asData?.value ?? const <ScrapbookMoment>[];
    if (moments.isEmpty) return const SizedBox.shrink();

    final palette = context.nookPalette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        height: 118,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: moments.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (BuildContext context, int idx) {
            final moment = moments[idx];
            Uint8List? imageBytes;
            if (moment.imageBase64Thumb != null &&
                moment.imageBase64Thumb!.isNotEmpty) {
              try {
                imageBytes = base64Decode(moment.imageBase64Thumb!);
              } catch (_) {
                imageBytes = null;
              }
            }
            return Container(
              width: imageBytes != null ? 164 : 184,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: palette.notebookPaperAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: palette.notebookStampAccent.withValues(alpha: 0.4),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: palette.notebookShadow.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.notebookBookmarkRed.withValues(
                            alpha: 0.16,
                          ),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          moment.moodTag,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: palette.notebookStampAccent,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (imageBytes != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.memory(
                            imageBytes,
                            width: 34,
                            height: 26,
                            fit: BoxFit.cover,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    moment.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: kNotebookHandwritingFont,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.notebookInk,
                    ),
                  ),
                  if (moment.quote.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      '“${moment.quote}”',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: palette.notebookInkSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
