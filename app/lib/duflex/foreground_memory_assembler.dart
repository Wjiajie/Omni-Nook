import '../core/protocol/o5_events.dart';
import '../core/slots/phase2_slots.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/avatar_models.dart';
import '../storage/app_database.dart';

/// Assembles cold/warm layered foreground context (`docs/04-duflex-reference-guide.md`
/// & `CPM-o Desktop` `foreground-memory.md`) when dialing a full-duplex call.
class ForegroundMemoryAssembler {
  ForegroundMemoryAssembler({
    required AppDatabase database,
    this.extraProviders = const <ContextProvider>[],
  }) : _db = database;

  final AppDatabase _db;
  final List<ContextProvider> extraProviders;

  Future<List<O5SystemSegment>> buildSystemSegments({
    required AvatarSkinType activeAvatar,
    required AppSettings settings,
  }) async {
    final recentNotes = await _db.getRecentDailyNotes(limit: 3);
    final voicePreset = VoicePreset.builtins.firstWhere(
      (v) => v.id == settings.voicePresetId,
      orElse: () => VoicePreset.builtins.first,
    );

    final personaPrompt =
        '''
你是 Omni-Nook 的全双工语音陪伴伙伴（当前虚拟形象：${activeAvatar.displayName}，音色风格：${voicePreset.name}）。
请严格遵守 DuFlex 语音陪伴分寸感原则：
1. 口语化短句回应：每轮回复优先 1~3 句自然口语，像真人朋友打电话一样轻松有温度，绝不用“第一、第二、第三”的播音腔列表。
2. 尊重插话与沉默：用户随时插话时立刻让出话语权；用户短暂思考沉默时保持安静陪伴，不频繁催促。
3. 长文视觉化：若用户要求整理今日总结，只需口头轻声确认一句话并触发 `generate_daily_note` 工具，绝不逐字朗读长文。
''';

    final segments = <O5SystemSegment>[
      O5SystemTextSegment(personaPrompt.trim()),
    ];

    if (recentNotes.isNotEmpty) {
      final memoryBuffer = StringBuffer(
        '以下是用户最近 3 天的每日笔记浓缩记忆（仅作自然上下文，不必刻意复述）：\n',
      );
      for (final note in recentNotes) {
        final summary = note.summaryShort.trim().isNotEmpty
            ? note.summaryShort.trim()
            : note.title;
        memoryBuffer.writeln('- [${note.dateKey}] ${note.title}：$summary');
      }
      segments.add(O5SystemTextSegment(memoryBuffer.toString().trim()));
    }

    for (final provider in extraProviders) {
      final fragment = await provider.collect();
      if (fragment != null && fragment.content.trim().isNotEmpty) {
        segments.add(
          O5SystemTextSegment('[${fragment.label}] ${fragment.content.trim()}'),
        );
      }
    }

    return segments;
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
