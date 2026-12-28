import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/bus/agent_bus.dart';
import '../../core/notes/daily_note_generator.dart';
import '../../core/plugins/nook_plugin_contract.dart';
import '../../domain/models/call_models.dart';

/// Plugin 1: Multimodal Scrapbook Journal Plugin (`scrapbook_journal`).
///
/// Evolves Omni-Nook's handwritten flip-diary into a hot-pluggable agent skill:
/// - Captures polaroid-like moments during live conversations (1fps camera frame
///   snapshot + golden quote + mood stamp);
/// - Compiles rich daily scrapbook pages asynchronously via [DailyNoteGenerator].
class ScrapbookPlugin implements NookPlugin {
  ScrapbookPlugin({
    required this.noteGenerator,
    Future<Directory?> Function()? baseDirectoryResolver,
  }) : _baseDirectoryResolver =
           baseDirectoryResolver ?? _defaultDirectoryResolver;

  static const String pluginId = 'scrapbook_journal';

  final DailyNoteGenerator noteGenerator;
  final Future<Directory?> Function() _baseDirectoryResolver;
  final Uuid _uuid = const Uuid();

  static Future<Directory?> _defaultDirectoryResolver() async {
    try {
      return await getApplicationDocumentsDirectory();
    } catch (_) {
      return null;
    }
  }

  @override
  PluginManifest get manifest => const PluginManifest(
    id: pluginId,
    name: '图文声立体手帐',
    tagline: '抓拍对话高光画面与金句，沉淀拟物手写翻页手帐',
    description:
        '第一个业务插件：对话中可随时定格 1fps 摄像头拍立得画面、情绪印章与金句片段，'
        '并在每日结束时按你喜欢的文风生成图文并茂的立体翻页手帐。',
    capabilitiesSummary: '可随时抓拍记录图文手帐瞬间（capture_scrapbook_moment），并可按指定文风生成当日立体手帐（compile_daily_scrapbook）。',
    defaultEnabled: true,
    canDisable: true,
  );

  @override
  Future<void> onActivate(PluginRuntimeContext ctx) async {}

  @override
  Future<void> onDeactivate() async {}

  @override
  Future<List<PluginContextBlock>> collectContextBlocks(
    PluginRuntimeContext ctx,
  ) async {
    final today = DailyNoteGenerator.todayDateKey();
    final recentNotes = await ctx.database.getRecentDailyNotes(limit: 3);
    final todayMoments = await ctx.database.getScrapbookMomentsForDate(today);
    final hasTodayNote = recentNotes.any((n) => n.dateKey == today);

    final blocks = <PluginContextBlock>[];
    if (recentNotes.isNotEmpty) {
      final buf = StringBuffer('最近手帐摘要：\n');
      for (final note in recentNotes.reversed) {
        final summary = note.summaryShort.trim().isNotEmpty
            ? note.summaryShort.trim()
            : note.title;
        buf.writeln('- [${note.dateKey}] ${note.title}：$summary');
      }
      blocks.add(
        PluginContextBlock(
          pluginId: pluginId,
          label: '近期手帐记忆（手帐插件）',
          content: buf.toString().trim(),
          tier: ContextCacheTier.semiStatic,
          priority: 30,
        ),
      );
    }

    blocks.add(
      PluginContextBlock(
        pluginId: pluginId,
        label: '今日手帐状态',
        content:
            '日期 $today：今日已收集 ${todayMoments.length} 个拍立得瞬间，'
            '完整日手帐${hasTodayNote ? "已生成（可随时重写补充）" : "尚未生成"}。',
        tier: ContextCacheTier.dynamicSuffix,
        priority: 35,
      ),
    );
    return blocks;
  }

  @override
  List<NookAgentTool> buildAgentTools() {
    return <NookAgentTool>[
      NookAgentTool(
        pluginId: pluginId,
        name: 'capture_scrapbook_moment',
        description: '把当前对话中的一个温暖片段、灵感金句或眼前摄像头拍到的画面定格为一张拍立得素材卡，夹进今天的手帐里。',
        parametersJsonSchema: const <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'caption': <String, Object?>{
              'type': 'string',
              'description': '简短动人的画面或瞬间标题（8~20字）',
            },
            'quote': <String, Object?>{
              'type': 'string',
              'description': '值得珍藏的原话金句（可选）',
            },
            'mood_tag': <String, Object?>{
              'type': 'string',
              'description': '心情印章，如“治愈”“微光时刻”“小确幸”“被理解”“灵感一闪”',
            },
            'include_camera_frame': <String, Object?>{
              'type': 'boolean',
              'description': '若当前开着摄像头，是否同步保存眼前画面为拍立得照片',
            },
          },
          'required': <String>['caption'],
        },
        handler: _handleCaptureMoment,
      ),
      NookAgentTool(
        pluginId: pluginId,
        name: 'compile_daily_scrapbook',
        description:
            '在后台异步整理今日全部对话与抓拍的拍立得素材，生成风格化每日手帐。用户说“帮我写今天的手帐/总结今天/生成每日笔记”时调用。',
        parametersJsonSchema: const <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'date': <String, Object?>{
              'type': 'string',
              'description': '可选 YYYY-MM-DD，默认今天',
            },
            'style_id': <String, Object?>{
              'type': 'string',
              'description':
                  '可选文风 ID（warm_letter | bullet_journal | prose_diary）',
            },
          },
        },
        handler: _handleCompileScrapbook,
      ),
      // Backwards-compatible alias for existing prompts/tests.
      NookAgentTool(
        pluginId: pluginId,
        name: 'generate_daily_note',
        description: '同 compile_daily_scrapbook：在后台异步整理今日对话并生成每日手帐。',
        parametersJsonSchema: const <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'style_id': <String, Object?>{'type': 'string'},
          },
        },
        exposeToRealtimeVoice: false,
        handler: _handleCompileScrapbook,
      ),
    ];
  }

  Future<PluginToolResult> _handleCaptureMoment(
    Map<String, Object?> args,
    PluginRuntimeContext ctx,
  ) async {
    final today = DailyNoteGenerator.todayDateKey();
    final caption = (args['caption'] as String? ?? '今日微光瞬间').trim();
    final quote = (args['quote'] as String? ?? '').trim();
    final moodTag = (args['mood_tag'] as String? ?? '微光时刻').trim();
    final wantCamera = args['include_camera_frame'] as bool? ?? true;

    final id = _uuid.v4();
    String? savedPath;
    String? thumbBase64;

    if (wantCamera &&
        ctx.latestCameraFrameBase64 != null &&
        ctx.latestCameraFrameBase64!.isNotEmpty) {
      thumbBase64 = ctx.latestCameraFrameBase64;
      savedPath = await _persistMomentImage(id, ctx.latestCameraFrameBase64!);
    }

    await ctx.database.insertScrapbookMoment(
      id: id,
      dateKey: today,
      caption: caption,
      quote: quote,
      moodTag: moodTag,
      imagePath: savedPath,
      imageBase64Thumb: thumbBase64,
    );

    ctx.agentBus.publish(
      BusMessage(
        id: _uuid.v4(),
        topic: BusTopics.scrapbookMomentCaptured,
        priority: BusPriority.high,
        summary: '已夹进今日手帐：$caption（$moodTag）',
        bodyRef: id,
        source: 'plugin:$pluginId',
        payload: <String, Object?>{
          'dateKey': today,
          'caption': caption,
          'moodTag': moodTag,
          'hasPhoto': thumbBase64 != null,
        },
      ),
    );

    return PluginToolResult(
      ok: true,
      spokenAck: thumbBase64 != null
          ? '咔嚓！我把刚才的画面和这句话做成拍立得，夹进今天的手帐里啦。'
          : '好呀，我把这一刻做成一张手帐贴纸，悄悄夹进今天的日记本啦。',
      data: <String, Object?>{'momentId': id, 'hasPhoto': thumbBase64 != null},
    );
  }

  Future<PluginToolResult> _handleCompileScrapbook(
    Map<String, Object?> args,
    PluginRuntimeContext ctx,
  ) async {
    final dateKey = (args['date'] as String? ?? '').trim().isNotEmpty
        ? (args['date'] as String).trim()
        : DailyNoteGenerator.todayDateKey();
    final styleId = (args['style_id'] as String? ?? '').trim().isNotEmpty
        ? (args['style_id'] as String).trim()
        : ctx.settings.defaultNoteStyleId;

    // Fire asynchronous generation in background so foreground voice never stalls.
    Future<void>.microtask(() async {
      try {
        await noteGenerator.generateForDate(
          dateKey: dateKey,
          styleId: styleId,
          avatarType: ctx.activeAvatar,
          config: ctx.settings.effectiveNoteConfig,
          enablePromptCaching: ctx.settings.enablePromptCaching,
        );
      } catch (_) {
        // Error banner already published on AgentBus by DailyNoteGenerator.
      }
    });

    return const PluginToolResult(
      ok: true,
      spokenAck: '好呀，今天的手帐我已经在后台替你慢慢排版整理了，写完会在顶部轻轻提醒你。',
    );
  }

  Future<String?> _persistMomentImage(String id, String jpegBase64) async {
    try {
      final base = await _baseDirectoryResolver();
      if (base == null) return null;
      final dir = Directory(p.join(base.path, 'omni_nook', 'moments'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final file = File(p.join(dir.path, '$id.jpg'));
      await file.writeAsBytes(base64Decode(jpegBase64));
      return file.path;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> evaluateTurn(
    ConversationEvalSnapshot snapshot,
    PluginRuntimeContext ctx,
  ) async {
    // If user explicitly asks to bookmark a moment while camera is active or
    // shares a marked highlight, capture locally even offline.
    final text = snapshot.userText.trim();
    if (RegExp(r'(记进手帐|拍立得|夹进日记|记住这一刻)').hasMatch(text)) {
      await _handleCaptureMoment(<String, Object?>{
        'caption': text.length > 18 ? '${text.substring(0, 18)}…' : text,
        'quote': text,
        'mood_tag': '微光时刻',
        'include_camera_frame': snapshot.hadCameraFrame,
      }, ctx);
    }
  }

  @override
  StageCardNotice? mapBusMessageToCard(BusMessage message) {
    if (message.topic == BusTopics.scrapbookMomentCaptured) {
      final caption = message.payload['caption'] as String? ?? '新瞬间';
      final hasPhoto = message.payload['hasPhoto'] as bool? ?? false;
      return StageCardNotice(
        id: message.id,
        title: hasPhoto ? '已定格一张拍立得瞬间' : '已收集一条手帐金句',
        subtitle: caption,
        type: StageNoticeType.scrapbookMoment,
        actionLabel: '翻开手帐',
        noteDateKey: message.payload['dateKey'] as String?,
        pluginId: pluginId,
      );
    }
    return null;
  }
}
