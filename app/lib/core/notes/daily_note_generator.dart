import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/avatar_models.dart';
import '../../domain/models/provider_models.dart';
import '../../storage/app_database.dart';
import '../bus/agent_bus.dart';
import '../cache/prompt_cache_optimizer.dart';
import '../llm/llm_provider_client.dart';
import '../slots/phase2_slots.dart';

class GeneratedNoteResult {
  const GeneratedNoteResult({
    required this.noteId,
    required this.dateKey,
    required this.title,
    required this.contentMarkdown,
    required this.providerDisplayName,
    this.cacheMetrics,
  });

  final String noteId;
  final String dateKey;
  final String title;
  final String contentMarkdown;
  final String providerDisplayName;
  final CacheUsageMetrics? cacheMetrics;
}

/// Generates styled daily conversation notes via the configured real LLM provider
/// (Google Gemini / Doubao Ark / MiniCPM-o / Custom OpenAI-compatible) using
/// cache-friendly prefix ordering and publishes progress events to [AgentBus].
class DailyNoteGenerator implements BackgroundTaskWorker {
  DailyNoteGenerator({
    required AppDatabase database,
    required AgentBus agentBus,
    LlmProviderClient? llmClient,
  }) : _db = database,
       _bus = agentBus,
       _llmClient = llmClient ?? LlmProviderClient();

  final AppDatabase _db;
  final AgentBus _bus;
  final LlmProviderClient _llmClient;
  final Uuid _uuid = const Uuid();

  /// Invariant static prefix (zero timestamps / IDs) so every style rewrite
  /// or repeated summary maximizes KV Prefix Cache hits.
  static const String _staticNoteSystemPrefix = '''
你是 Omni-Nook 的每日对话笔记整理伙伴。你的任务是将用户与 AI 陪伴伙伴的真实当日对话流水，提炼为有温度、结构清晰、便于长期回顾与搜索的 Markdown 笔记。
输出规范：
1. 第一行必须以 `# 标题` 开头（简洁传神、不含日期前缀冗余符号）；
2. 空一行后直接输出正文 Markdown；
3. 忠于真实对话内容，不捏造未聊到的事实。
''';

  @override
  String get workerId => 'daily_note_cloud_worker';

  @override
  bool canHandle(String kind) => kind == 'daily_note.generate';

  @override
  Future<BackgroundTaskOutcome> execute(BackgroundTaskRequest request) async {
    final dateKey = request.arguments['dateKey'] as String? ?? todayDateKey();
    final styleId = request.arguments['styleId'] as String? ?? 'warm_letter';
    final avatarType = AvatarSkinType.fromId(
      request.arguments['avatarType'] as String?,
    );
    final config = request.arguments['config'] as ProviderProfileConfig?;
    final enableCaching =
        request.arguments['enablePromptCaching'] as bool? ?? true;

    if (config == null) {
      return BackgroundTaskOutcome(
        taskId: request.taskId,
        succeeded: false,
        shortSummary: '未配置每日笔记模型',
        errorMessage: '请前往设置页填写 API Key',
      );
    }

    try {
      final result = await generateForDate(
        dateKey: dateKey,
        styleId: styleId,
        avatarType: avatarType,
        config: config,
        enablePromptCaching: enableCaching,
      );
      return BackgroundTaskOutcome(
        taskId: request.taskId,
        succeeded: true,
        shortSummary: '《${result.title}》已整理完毕',
        bodyRef: result.noteId,
      );
    } catch (e) {
      return BackgroundTaskOutcome(
        taskId: request.taskId,
        succeeded: false,
        shortSummary: '每日笔记生成失败',
        errorMessage: '$e',
      );
    }
  }

  static String todayDateKey([DateTime? now]) {
    return DateFormat('yyyy-MM-dd').format(now ?? DateTime.now());
  }

  Future<GeneratedNoteResult> generateForDate({
    required String dateKey,
    required String styleId,
    required AvatarSkinType avatarType,
    required ProviderProfileConfig config,
    bool enablePromptCaching = true,
  }) async {
    if (!config.hasLlmCredentials) {
      throw StateError(
        '尚未配置 ${config.descriptor.displayName} 的 API Key，请前往设置页填写后再生成每日笔记。',
      );
    }

    final dayMessages = await _db.getMessagesForDate(dateKey);
    final dayMoments = await _db.getScrapbookMomentsForDate(dateKey);
    if (dayMessages.isEmpty && dayMoments.isEmpty) {
      throw StateError('$dateKey 暂无对话或手帐素材，先和虚拟伙伴聊几句后再来整理手帐吧。');
    }

    _bus.publish(
      BusMessage(
        id: _uuid.v4(),
        topic: BusTopics.noteGenerating,
        priority: BusPriority.normal,
        summary: '正在整理 $dateKey 的对话笔记…',
        source: 'brain',
        payload: <String, Object?>{'dateKey': dateKey, 'styleId': styleId},
      ),
    );

    try {
      final style =
          await _db.getNoteStyleById(styleId) ??
          (await _db.getAllNoteStyles()).first;

      // Append-only chronological transcript ensures identical prefix across style rewrites.
      final transcriptLines = dayMessages
          .map((Message m) {
            final speaker = m.role == 'user'
                ? '用户'
                : (m.role == 'assistant' ? '伙伴' : '事件');
            final cam = m.hadCameraFrame ? ' [含视觉画面]' : '';
            return '[$speaker$cam]: ${m.transcript}';
          })
          .join('\n');

      final momentsSection = dayMoments.isEmpty
          ? ''
          : '\n\n当日抓拍的立体手帐瞬间素材：\n${dayMoments.map((ScrapbookMoment m) {
              final photo = m.imageBase64Thumb != null ? ' [附拍立得画面]' : '';
              final quote = m.quote.isNotEmpty ? ' · 金句：“${m.quote}”' : '';
              return '- [${m.moodTag}]$photo ${m.caption}$quote';
            }).join('\n')}';

      final prompt = StructuredPromptPayload(
        staticPrefix: _staticNoteSystemPrefix,
        semiStaticContext: '当日对话流水（按时间正序）：\n$transcriptLines$momentsSection',
        dynamicSuffix:
            '日期：$dateKey\n'
            '陪伴形象：${avatarType.displayName}\n'
            '目标文风（${style.name}）：${style.systemPrompt}',
      );

      final completion = await _llmClient.generate(
        config: config,
        prompt: prompt,
        enablePromptCaching: enablePromptCaching,
      );

      final (String title, String markdown) = _splitTitleAndBody(
        dateKey: dateKey,
        rawText: completion.text,
      );

      final existing = await _db.getDailyNoteByDate(dateKey);
      final noteId = existing?.id ?? _uuid.v4();
      final compact = markdown
          .replaceAll(RegExp(r'[#>*`\-]+'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final summaryShort = compact.length > 110
          ? '${compact.substring(0, 110)}…'
          : compact;

      await _db.upsertDailyNote(
        id: noteId,
        dateKey: dateKey,
        styleId: style.id,
        avatarType: avatarType.id,
        title: title,
        contentMarkdown: markdown,
        summaryShort: summaryShort,
        isEditedByUser: false,
        updatedAt: DateTime.now(),
      );

      _bus.publish(
        BusMessage(
          id: _uuid.v4(),
          topic: BusTopics.noteCompleted,
          priority: BusPriority.high,
          summary: '今日笔记《$title》已生成',
          bodyRef: noteId,
          source: 'brain',
          payload: <String, Object?>{
            'dateKey': dateKey,
            'noteId': noteId,
            'title': title,
            'styleName': style.name,
            if (completion.cacheMetrics != null)
              'cacheSummary': completion.cacheMetrics!.toReadableSummary(),
          },
        ),
      );

      return GeneratedNoteResult(
        noteId: noteId,
        dateKey: dateKey,
        title: title,
        contentMarkdown: markdown,
        providerDisplayName: config.descriptor.displayName,
        cacheMetrics: completion.cacheMetrics,
      );
    } catch (e) {
      _bus.publish(
        BusMessage(
          id: _uuid.v4(),
          topic: BusTopics.noteFailed,
          priority: BusPriority.high,
          summary: '生成每日笔记时遇到问题：$e',
          source: 'brain',
        ),
      );
      rethrow;
    }
  }

  Future<({bool ok, String message})> testConnectivity(
    ProviderProfileConfig config,
  ) {
    return _llmClient.testConnectivity(config);
  }

  (String title, String body) _splitTitleAndBody({
    required String dateKey,
    required String rawText,
  }) {
    var cleaned = rawText.replaceAll('\r\n', '\n').trim();
    // Strip outer fenced code blocks (e.g. ```markdown ... ```) emitted by some LLMs.
    final fenceMatch = RegExp(
      r'^```(?:markdown|md)?\s*\n([\s\S]*?)\n```$',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (fenceMatch != null) {
      cleaned = (fenceMatch.group(1) ?? '').trim();
    }
    final lines = cleaned.split('\n');
    final firstNonEmptyIdx = lines.indexWhere(
      (String l) => l.trim().isNotEmpty,
    );
    if (firstNonEmptyIdx >= 0 &&
        lines[firstNonEmptyIdx].trim().startsWith('#')) {
      final parsedTitle = lines[firstNonEmptyIdx]
          .trim()
          .replaceFirst(RegExp(r'^#+\s*'), '')
          .trim();
      final parsedBody = lines.skip(firstNonEmptyIdx + 1).join('\n').trim();
      return (
        parsedTitle.isNotEmpty ? parsedTitle : '$dateKey 的对话小结',
        parsedBody.isNotEmpty ? parsedBody : cleaned,
      );
    }
    return ('$dateKey 的对话小结', cleaned);
  }
}
