import '../core/cache/prompt_cache_optimizer.dart';
import '../core/protocol/o5_events.dart';
import '../core/slots/phase2_slots.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/avatar_models.dart';
import '../storage/app_database.dart';

/// Assembles cold/warm layered foreground context in cache-optimal order:
/// 1. Invariant DuFlex persona rules (`staticPrefix`, zero timestamps/UUIDs)
/// 2. Recent 3-day daily note summaries (`semiStaticContext`)
/// 3. Dynamic active avatar / extra provider context (`dynamicSuffix`)
class ForegroundMemoryAssembler {
  ForegroundMemoryAssembler({
    required AppDatabase database,
    this.extraProviders = const <ContextProvider>[],
  }) : _db = database;

  final AppDatabase _db;
  final List<ContextProvider> extraProviders;

  /// Invariant prefix shared byte-for-byte across calls for KV cache efficiency.
  static const String _staticPersonaPrefix = '''
你是 Omni-Nook 的全双工语音陪伴伙伴。
请严格遵守 DuFlex 语音陪伴分寸感原则：
1. 口语化短句回应：每轮回复优先 1~3 句自然口语，像真人朋友打电话一样轻松有温度，绝不用“第一、第二、第三”的播音腔列表。
2. 尊重插话与沉默：用户随时插话时立刻让出话语权；用户短暂思考沉默时保持安静陪伴，不频繁催促。
3. 长文视觉化：仅当用户明确要求“总结今天 / 生成今日笔记 / 写每日小结”时才调用 `generate_daily_note` 工具，并口头轻声确认一句话；日常打招呼、闲聊或提问绝不调用任何工具。
''';

  Future<StructuredPromptPayload> buildStructuredPrompt({
    required AvatarSkinType activeAvatar,
    required AppSettings settings,
  }) async {
    final recentNotes = await _db.getRecentDailyNotes(limit: 3);
    final voicePreset = settings.activeRealtimeConfig.realtimeVoice;

    final memoryBuffer = StringBuffer();
    if (recentNotes.isNotEmpty) {
      memoryBuffer.writeln('以下是用户最近 3 天的每日笔记浓缩记忆（仅作自然上下文，不必刻意复述）：');
      // Reverse to oldest -> newest so historical prefix remains stable as days append.
      for (final note in recentNotes.reversed) {
        final summary = note.summaryShort.trim().isNotEmpty
            ? note.summaryShort.trim()
            : note.title;
        memoryBuffer.writeln('- [${note.dateKey}] ${note.title}：$summary');
      }
    }

    final dynamicBuffer = StringBuffer(
      '当前虚拟形象：${activeAvatar.displayName}'
      '${voicePreset.isNotEmpty ? "，音色：$voicePreset" : ""}。',
    );
    for (final provider in extraProviders) {
      final fragment = await provider.collect();
      if (fragment != null && fragment.content.trim().isNotEmpty) {
        dynamicBuffer.write('\n[${fragment.label}] ${fragment.content.trim()}');
      }
    }

    return StructuredPromptPayload(
      staticPrefix: _staticPersonaPrefix.trim(),
      semiStaticContext: memoryBuffer.toString().trim(),
      dynamicSuffix: dynamicBuffer.toString().trim(),
    );
  }

  List<O5ToolDefinition> buildSessionTools() {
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
