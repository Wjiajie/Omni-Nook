import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/avatar_models.dart';
import '../../storage/app_database.dart';
import '../bus/agent_bus.dart';
import '../slots/phase2_slots.dart';

class GeneratedNoteResult {
  const GeneratedNoteResult({
    required this.noteId,
    required this.dateKey,
    required this.title,
    required this.contentMarkdown,
    required this.usedRemoteLlm,
  });

  final String noteId;
  final String dateKey;
  final String title;
  final String contentMarkdown;
  final bool usedRemoteLlm;
}

/// Generates styled daily conversation notes via OpenAI-compatible Cloud LLM API
/// (or local structured synthesis in Demo / offline mode) and publishes status
/// updates to [AgentBus].
class DailyNoteGenerator implements BackgroundTaskWorker {
  DailyNoteGenerator({
    required AppDatabase database,
    required AgentBus agentBus,
    http.Client? httpClient,
  }) : _db = database,
       _bus = agentBus,
       _http = httpClient ?? http.Client();

  final AppDatabase _db;
  final AgentBus _bus;
  final http.Client _http;
  final Uuid _uuid = const Uuid();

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
    final config =
        request.arguments['connection'] as ModelConnectionConfig? ??
        const ModelConnectionConfig();

    try {
      final result = await generateForDate(
        dateKey: dateKey,
        styleId: styleId,
        avatarType: avatarType,
        config: config,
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
    required ModelConnectionConfig config,
  }) async {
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
      final dayMessages = await _db.getMessagesForDate(dateKey);

      late final String title;
      late final String markdown;
      var usedRemote = false;

      if (config.hasSummaryCredentials && dayMessages.isNotEmpty) {
        final remote = await _callOpenAiCompatibleLlm(
          dateKey: dateKey,
          style: style,
          avatarType: avatarType,
          messages: dayMessages,
          config: config,
        );
        title = remote.title;
        markdown = remote.markdown;
        usedRemote = true;
      } else {
        final local = _synthesizeLocalFallbackNote(
          dateKey: dateKey,
          style: style,
          avatarType: avatarType,
          messages: dayMessages,
        );
        title = local.title;
        markdown = local.markdown;
      }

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
          },
        ),
      );

      return GeneratedNoteResult(
        noteId: noteId,
        dateKey: dateKey,
        title: title,
        contentMarkdown: markdown,
        usedRemoteLlm: usedRemote,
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

  /// Tests OpenAI-compatible Summary LLM connectivity using `/models` or lightweight completion.
  Future<({bool ok, String message})> testSummaryLlmConnectivity(
    ModelConnectionConfig config,
  ) async {
    if (!config.hasSummaryCredentials) {
      return (ok: false, message: '请先填写总结模型 Base URL、API Key 与模型名');
    }
    try {
      final base = config.summaryLlmBaseUrl.trim().replaceAll(
        RegExp(r'/+$'),
        '',
      );
      final uri = Uri.parse('$base/models');
      final response = await _http
          .get(
            uri,
            headers: <String, String>{
              'Authorization': 'Bearer ${config.summaryLlmApiKey.trim()}',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return (ok: true, message: '云端总结模型接口连通正常（HTTP ${response.statusCode}）');
      }
      return (
        ok: false,
        message: '接口返回 HTTP ${response.statusCode}，请检查 API Key 或地址',
      );
    } catch (e) {
      return (ok: false, message: '网络请求失败：$e');
    }
  }

  Future<({String title, String markdown})> _callOpenAiCompatibleLlm({
    required String dateKey,
    required NoteStyle style,
    required AvatarSkinType avatarType,
    required List<Message> messages,
    required ModelConnectionConfig config,
  }) async {
    final base = config.summaryLlmBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/chat/completions');
    final transcriptLines = messages
        .map((m) {
          final speaker = m.role == 'user'
              ? '用户'
              : (m.role == 'assistant'
                    ? '伙伴(${avatarType.displayName})'
                    : '事件');
          final cam = m.hadCameraFrame ? ' [开启了摄像头画面]' : '';
          return '[$speaker$cam]: ${m.transcript}';
        })
        .join('\n');

    final body = jsonEncode(<String, Object?>{
      'model': config.summaryLlmModel.trim(),
      'temperature': 0.7,
      'messages': <Map<String, String>>[
        <String, String>{
          'role': 'system',
          'content':
              '你是 Omni-Nook 的每日笔记整理伙伴（当前形象：${avatarType.displayName}）。\n'
              '文风要求（${style.name}）：${style.systemPrompt}\n'
              '请严格返回 Markdown：第一行以 `# 标题` 开头，随后空一行书写正文。',
        },
        <String, String>{
          'role': 'user',
          'content': '日期：$dateKey\n以下是今日真实对话流水：\n$transcriptLines',
        },
      ],
    });

    final response = await _http
        .post(
          uri,
          headers: <String, String>{
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${config.summaryLlmApiKey.trim()}',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body) as Map<String, Object?>;
    final choices = decoded['choices'] as List<Object?>? ?? const <Object?>[];
    final first = choices.isNotEmpty
        ? choices.first as Map<String, Object?>
        : const <String, Object?>{};
    final message =
        first['message'] as Map<String, Object?>? ?? const <String, Object?>{};
    final rawText = (message['content'] as String? ?? '').trim();
    if (rawText.isEmpty) {
      throw Exception('模型返回内容为空');
    }

    final lines = rawText.split('\n');
    String parsedTitle = '$dateKey 的对话小结';
    String parsedBody = rawText;
    if (lines.first.trim().startsWith('#')) {
      parsedTitle = lines.first.replaceFirst(RegExp(r'^#+\s*'), '').trim();
      parsedBody = lines.skip(1).join('\n').trim();
    }
    return (
      title: parsedTitle,
      markdown: parsedBody.isEmpty ? rawText : parsedBody,
    );
  }

  ({String title, String markdown}) _synthesizeLocalFallbackNote({
    required String dateKey,
    required NoteStyle style,
    required AvatarSkinType avatarType,
    required List<Message> messages,
  }) {
    final userLines = messages
        .where((m) => m.role == 'user' && m.transcript.trim().isNotEmpty)
        .map((m) => m.transcript.trim())
        .toList();
    final assistantLines = messages
        .where((m) => m.role == 'assistant' && m.transcript.trim().isNotEmpty)
        .map((m) => m.transcript.trim())
        .toList();
    final usedCamera = messages.any((m) => m.hadCameraFrame);

    final highlights = userLines.isEmpty
        ? <String>['在舞台主页完成了首次语音优先陪伴体验', '测试了双虚拟形象（流动光晕 / 可爱小动物）的切换与互动']
        : userLines.take(4).toList();

    final companionName = avatarType == AvatarSkinType.aura ? '光晕伙伴' : '小动物伙伴';

    switch (style.id) {
      case 'bullet_journal':
        final bullets = highlights.map((h) => '- $h').join('\n');
        return (
          title: '$dateKey · 极简子弹笔记',
          markdown:
              '''
### 今日要点
$bullets
${usedCamera ? '- 通话中开启了摄像头实时视觉感知（1fps 低功耗抽帧）\n' : ''}
### 灵感与结论
- ${assistantLines.isNotEmpty ? assistantLines.last : '保持语音优先、文字退居次席的轻松交流节奏。'}

### 明日待办
- [ ] 在设置页配置 MiniCPM-o 5.5 与云端总结模型 API Key，开启真实全双工对话
- [ ] 睡前 3 分钟语音复盘今天最值得记录的一件事
''',
        );
      case 'prose_diary':
        final lead = highlights.first;
        return (
          title: '$dateKey · 晚风与回声',
          markdown:
              '''
今天和 $companionName 断断续续聊了一会儿。最先落进记忆里的，是你提到的那句「$lead」。

没有密密麻麻的聊天气泡催促回复，声音与光影在屏幕中央轻轻起伏，${usedCamera ? '镜头偶一抬起，也把眼前的一帧光景留在了对话里。' : '偶尔安静几秒，也只剩柔和的呼吸感。'}

当一天的喧嚣慢慢沉下来，这些零散的话语被整理成纸页上的几行字。明天太阳升起时，它们会化作开场时轻轻的一句默契问候。
''',
        );
      case 'warm_letter':
      default:
        final quoteBlock = highlights.map((h) => '> 「$h」').join('\n');
        return (
          title: '$dateKey · 给今天的你',
          markdown:
              '''
亲爱的朋友：

今天和你聊天很开心，我把你刚分享过的几个片段悄悄替你收好了：

$quoteBlock

${usedCamera ? '谢谢你打开镜头让我看见你身边的画面，那让这场对话更有温度。\n\n' : ''}无论今天是充实还是有一点疲惫，能把脑海里的想法说出来，本身就已经很好了。如果你配置好了云端总结大模型 Key，下一次我会用更细腻的长文理解替你润色这封信；在此之前，随时可以点击上方文风胶囊换一种口吻重写哦。

晚安，明天见。  
—— 你的 $companionName · Omni-Nook
''',
        );
    }
  }
}
