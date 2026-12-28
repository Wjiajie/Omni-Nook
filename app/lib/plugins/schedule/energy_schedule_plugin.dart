import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/bus/agent_bus.dart';
import '../../core/notes/daily_note_generator.dart';
import '../../core/plugins/nook_plugin_contract.dart';
import '../../domain/models/call_models.dart';
import '../../storage/app_database.dart';
import 'native_calendar_bridge.dart';

@immutable
class EnergyRebalanceProposal {
  const EnergyRebalanceProposal({
    required this.id,
    required this.dateKey,
    required this.energyLevel,
    required this.summary,
    required this.keptBlockIds,
    required this.deferredBlockIds,
    required this.recoveryBlockTitle,
    required this.recoveryDurationMin,
  });

  final String id;
  final String dateKey;
  final int energyLevel;
  final String summary;
  final List<String> keptBlockIds;
  final List<String> deferredBlockIds;
  final String recoveryBlockTitle;
  final int recoveryDurationMin;
}

/// Plugin 2: Energy-Aware Schedule Plugin (`energy_schedule`, Plan S1).
///
/// Combines user emotional/physical energy battery (1..5) with flexible time
/// blocks, proposing compassionate schedule rebalancing when energy dips, plus
/// optional native system calendar sync (iOS EventKit / Android Calendar).
class EnergySchedulePlugin implements NookPlugin {
  EnergySchedulePlugin({
    required AppDatabase database,
    required this.calendarBridge,
  }) : _db = database;

  static const String pluginId = 'energy_schedule';

  final AppDatabase _db;
  final NativeCalendarBridge calendarBridge;
  final Uuid _uuid = const Uuid();

  final Map<String, EnergyRebalanceProposal> _pendingProposals =
      <String, EnergyRebalanceProposal>{};

  bool _syncSystemCalendar = false;

  bool get syncSystemCalendar => _syncSystemCalendar;

  @override
  PluginManifest get manifest => const PluginManifest(
    id: pluginId,
    name: '能量自适应日程',
    tagline: '按你今天的情绪与体力电量弹性排程，支持系统日历可选同步',
    description:
        '第二个业务插件：把心理电量（1~5格）与弹性时间块打通。疲惫时帮你守住刚性任务、'
        '把非紧急高耗能事项顺延明天并插入喘息留白；支持可选读写手机系统日历。',
    capabilitiesSummary:
        '可记录身心电量（update_energy_level）、语音增改弹性时间块（upsert_schedule_block），'
        '并在用户疲惫/过载时提出一键采纳的能量重排方案（propose_energy_rebalance）。',
    defaultEnabled: true,
    canDisable: true,
    requiredPermissions: <String>['calendar (可选，开启系统日历同步时申请)'],
  );

  @override
  Future<void> onActivate(PluginRuntimeContext ctx) async {
    await _loadPluginConfig();
  }

  @override
  Future<void> onDeactivate() async {}

  Future<void> _loadPluginConfig() async {
    final row = await _db.getPluginState(pluginId);
    if (row == null) return;
    try {
      final decoded = jsonDecode(row.configJson);
      if (decoded is Map) {
        _syncSystemCalendar = decoded['syncSystemCalendar'] as bool? ?? false;
      }
    } catch (_) {
      _syncSystemCalendar = false;
    }
  }

  Future<bool> setSystemCalendarSyncEnabled(bool enabled) async {
    if (enabled) {
      final granted = await calendarBridge.requestPermission();
      if (!granted) {
        _syncSystemCalendar = false;
        await _persistConfig();
        return false;
      }
    }
    _syncSystemCalendar = enabled;
    await _persistConfig();
    return _syncSystemCalendar;
  }

  Future<void> _persistConfig() async {
    final existing = await _db.getPluginState(pluginId);
    await _db.upsertPluginState(
      pluginId: pluginId,
      enabled: existing?.enabled ?? true,
      configJson: jsonEncode(<String, Object?>{
        'syncSystemCalendar': _syncSystemCalendar,
      }),
    );
  }

  @override
  Future<List<PluginContextBlock>> collectContextBlocks(
    PluginRuntimeContext ctx,
  ) async {
    await _loadPluginConfig();
    final today = DailyNoteGenerator.todayDateKey();
    final energy = await _db.getLatestEnergyLogForDate(today);
    final blocks = await _db.getScheduleBlocksForDate(today);

    final buf = StringBuffer();
    if (energy != null) {
      buf.writeln(
        '今日身心电量：${energy.level}/5（${energyLabel(energy.level)}）'
        '${energy.moodNote.isNotEmpty ? "，备注：${energy.moodNote}" : ""}',
      );
    } else {
      buf.writeln('今日身心电量：尚未打卡（可在闲聊中自然感知并记录）');
    }

    final activeBlocks = blocks
        .where(
          (ScheduleBlock b) =>
              b.status != 'completed' && b.status != 'deferred',
        )
        .toList();
    if (activeBlocks.isEmpty) {
      buf.writeln('今日内置弹性日程：暂无待办时间块。');
    } else {
      buf.writeln('今日剩余时间块：');
      for (final b in activeBlocks.take(6)) {
        final timeStr = b.startAt != null
            ? DateFormat('HH:mm').format(b.startAt!)
            : '弹性时段';
        buf.writeln(
          '- [$timeStr · ${b.durationMin}m] ${b.title} '
          '(耗能:${b.energyCost}, 弹性:${b.flexibility})',
        );
      }
    }

    if (_syncSystemCalendar) {
      final now = DateTime.now();
      final dayStart = DateTime(now.year, now.month, now.day);
      final dayEnd = dayStart.add(const Duration(days: 1));
      final busySlots = await calendarBridge.fetchBusySlots(
        start: dayStart,
        end: dayEnd,
      );
      if (busySlots.isNotEmpty) {
        buf.writeln('手机系统日历已有占档（注意防撞车）：');
        for (final s in busySlots.take(5)) {
          buf.writeln(
            '- ${DateFormat('HH:mm').format(s.startAt)}~'
            '${DateFormat('HH:mm').format(s.endAt)} ${s.title}',
          );
        }
      }
    }

    return <PluginContextBlock>[
      PluginContextBlock(
        pluginId: pluginId,
        label: '今日能量状态与日程快照',
        content: buf.toString().trim(),
        tier: ContextCacheTier.dynamicSuffix,
        priority: 40,
      ),
    ];
  }

  @override
  List<NookAgentTool> buildAgentTools() {
    return <NookAgentTool>[
      NookAgentTool(
        pluginId: pluginId,
        name: 'update_energy_level',
        description: '记录用户此刻的身心电量（1=极度疲惫，3=平稳，5=元气满满）及简短情绪状态。',
        parametersJsonSchema: const <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'level': <String, Object?>{
              'type': 'integer',
              'description': '1 到 5 之间的整数电量',
            },
            'mood_note': <String, Object?>{
              'type': 'string',
              'description': '简短原因或状态，如“昨晚熬夜没睡好”',
            },
          },
          'required': <String>['level'],
        },
        handler: _handleUpdateEnergy,
      ),
      NookAgentTool(
        pluginId: pluginId,
        name: 'upsert_schedule_block',
        description: '从对话中新增一条带耗能与弹性属性的时间块日程。',
        parametersJsonSchema: const <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'title': <String, Object?>{'type': 'string', 'description': '日程标题'},
            'date': <String, Object?>{
              'type': 'string',
              'description': '可选 YYYY-MM-DD，默认今天',
            },
            'start_time': <String, Object?>{
              'type': 'string',
              'description': '可选 HH:mm，如 14:30',
            },
            'duration_min': <String, Object?>{
              'type': 'integer',
              'description': '时长（分钟），默认 30',
            },
            'energy_cost': <String, Object?>{
              'type': 'string',
              'description': 'low | medium | high',
            },
            'flexibility': <String, Object?>{
              'type': 'string',
              'description': 'fixed（刚性必做）| flexible（可挪动）| optional（可选）',
            },
            'notes': <String, Object?>{'type': 'string'},
          },
          'required': <String>['title'],
        },
        handler: _handleUpsertSchedule,
      ),
      NookAgentTool(
        pluginId: pluginId,
        name: 'propose_energy_rebalance',
        description:
            '当用户表达疲惫、焦虑或任务过载时调用：结合当前身心电量自动评估今日待办，'
            '保住刚性任务、把非紧急高耗能任务建议顺延至明天，并插入喘息留白块，在屏幕上弹出“一键批准”卡片。',
        parametersJsonSchema: const <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'energy_level': <String, Object?>{
              'type': 'integer',
              'description': '当前评估电量 1..5',
            },
            'mood_note': <String, Object?>{'type': 'string'},
            'focus_goal': <String, Object?>{
              'type': 'string',
              'description': '今天最需要保住的一件事（可选）',
            },
          },
          'required': <String>['energy_level'],
        },
        handler: _handleProposeRebalance,
      ),
    ];
  }

  Future<PluginToolResult> _handleUpdateEnergy(
    Map<String, Object?> args,
    PluginRuntimeContext ctx,
  ) async {
    final today = DailyNoteGenerator.todayDateKey();
    final level = ((args['level'] as num?)?.toInt() ?? 3).clamp(1, 5);
    final note = (args['mood_note'] as String? ?? '').trim();

    await _db.insertEnergyLog(
      id: _uuid.v4(),
      dateKey: today,
      level: level,
      moodNote: note,
    );

    ctx.agentBus.publish(
      BusMessage(
        id: _uuid.v4(),
        topic: BusTopics.scheduleUpdated,
        priority: BusPriority.normal,
        summary: '今日能量已更新为 $level/5（${energyLabel(level)}）',
        source: 'plugin:$pluginId',
      ),
    );

    return PluginToolResult(
      ok: true,
      spokenAck: level <= 2
          ? '知道你今天电量有点偏低了，咱们只保住最重要的事，不勉强自己。'
          : '收到，已经记下你今天的状态是${energyLabel(level)}啦。',
    );
  }

  Future<PluginToolResult> _handleUpsertSchedule(
    Map<String, Object?> args,
    PluginRuntimeContext ctx,
  ) async {
    final title = (args['title'] as String? ?? '').trim();
    if (title.isEmpty) {
      return const PluginToolResult(ok: false, spokenAck: '要记哪件事进日程呢？');
    }

    final dateKey = (args['date'] as String? ?? '').trim().isNotEmpty
        ? (args['date'] as String).trim()
        : DailyNoteGenerator.todayDateKey();
    final durationMin = ((args['duration_min'] as num?)?.toInt() ?? 30).clamp(
      10,
      360,
    );
    final energyCost = _normalizeEnergyCost(
      args['energy_cost'] as String? ?? 'medium',
    );
    final flexibility = _normalizeFlexibility(
      args['flexibility'] as String? ?? 'flexible',
    );
    final notes = (args['notes'] as String? ?? '').trim();
    final startAt = _parseStartTime(dateKey, args['start_time'] as String?);

    final id = _uuid.v4();
    String? extEventId;
    if (_syncSystemCalendar && startAt != null) {
      extEventId = await calendarBridge.upsertEvent(
        title: title,
        notes: notes.isNotEmpty ? notes : 'Omni-Nook 能量日程（耗能：$energyCost）',
        startAt: startAt,
        endAt: startAt.add(Duration(minutes: durationMin)),
      );
    }

    await _db.upsertScheduleBlock(
      id: id,
      dateKey: dateKey,
      title: title,
      notes: notes,
      startAt: startAt,
      durationMin: durationMin,
      energyCost: energyCost,
      flexibility: flexibility,
      status: 'pending',
      externalCalendarEventId: extEventId,
    );

    ctx.agentBus.publish(
      BusMessage(
        id: _uuid.v4(),
        topic: BusTopics.scheduleUpdated,
        priority: BusPriority.normal,
        summary: '已加入能量日程：$title',
        bodyRef: id,
        source: 'plugin:$pluginId',
      ),
    );

    return PluginToolResult(
      ok: true,
      spokenAck: extEventId != null
          ? '好呀，我把「$title」放进能量日程，也顺手同步到手机日历啦。'
          : '好呀，我把「$title」放进你的能量日程里啦。',
      data: <String, Object?>{
        'blockId': id,
        'syncedCalendar': extEventId != null,
      },
    );
  }

  Future<PluginToolResult> _handleProposeRebalance(
    Map<String, Object?> args,
    PluginRuntimeContext ctx,
  ) async {
    final today = DailyNoteGenerator.todayDateKey();
    final level = ((args['energy_level'] as num?)?.toInt() ?? 2).clamp(1, 5);
    final moodNote = (args['mood_note'] as String? ?? '').trim();
    final focusGoal = (args['focus_goal'] as String? ?? '').trim();

    await _db.insertEnergyLog(
      id: _uuid.v4(),
      dateKey: today,
      level: level,
      moodNote: moodNote,
    );

    final blocks = await _db.getScheduleBlocksForDate(today);
    final pending = blocks
        .where(
          (ScheduleBlock b) =>
              b.status != 'completed' && b.status != 'deferred',
        )
        .toList();

    final kept = <ScheduleBlock>[];
    final deferred = <ScheduleBlock>[];

    for (final b in pending) {
      final isFocus =
          focusGoal.isNotEmpty &&
          b.title.toLowerCase().contains(focusGoal.toLowerCase());
      if (b.flexibility == 'fixed' || isFocus) {
        kept.add(b);
      } else if (level <= 2 &&
          (b.flexibility == 'optional' || b.energyCost == 'high')) {
        deferred.add(b);
      } else if (level == 1 && kept.length >= 2) {
        deferred.add(b);
      } else {
        kept.add(b);
      }
    }

    final recoveryTitle = level <= 2 ? '留白喘息：下楼散步 / 喝杯热饮' : '轻放松：拉伸 15 分钟';
    final recoveryMin = level <= 2 ? 25 : 15;

    final keptNames = kept.map((b) => '「${b.title}」').take(2).join('、');
    final deferredNames = deferred.map((b) => '「${b.title}」').take(2).join('、');
    final summary = deferred.isNotEmpty
        ? '电量 $level/5：先保住${keptNames.isNotEmpty ? keptNames : "核心事项"}，把$deferredNames挪到明天，并插入 $recoveryMin 分钟喘息留白。'
        : '电量 $level/5：今日任务不算太重，已为你预留 $recoveryMin 分钟「$recoveryTitle」。';

    final proposalId = _uuid.v4();
    final proposal = EnergyRebalanceProposal(
      id: proposalId,
      dateKey: today,
      energyLevel: level,
      summary: summary,
      keptBlockIds: kept.map((b) => b.id).toList(),
      deferredBlockIds: deferred.map((b) => b.id).toList(),
      recoveryBlockTitle: recoveryTitle,
      recoveryDurationMin: recoveryMin,
    );
    _pendingProposals[proposalId] = proposal;

    ctx.agentBus.publish(
      BusMessage(
        id: _uuid.v4(),
        topic: BusTopics.scheduleProposed,
        priority: BusPriority.high,
        summary: summary,
        bodyRef: proposalId,
        source: 'plugin:$pluginId',
        payload: <String, Object?>{
          'proposalId': proposalId,
          'energyLevel': level,
          'deferredCount': deferred.length,
          'recoveryTitle': recoveryTitle,
        },
      ),
    );

    return PluginToolResult(
      ok: true,
      spokenAck: deferred.isNotEmpty
          ? '听出来你今天有点累了，我帮你把${deferred.length}件不急的事挪到明天，留出$recoveryMin分钟喘口气，重排卡片发在屏幕上了，点一下就生效。'
          : '听出来你今天状态需要照顾一下，我帮你留出$recoveryMin分钟喘息时间，卡片发在屏幕上了，点一下就生效。',
      data: <String, Object?>{'proposalId': proposalId},
    );
  }

  /// Applies a user-approved energy rebalance proposal (defers non-urgent tasks
  /// to tomorrow, inserts the recovery break, and optionally syncs calendar).
  Future<bool> applyRebalanceProposal(String proposalId) async {
    final proposal = _pendingProposals.remove(proposalId);
    if (proposal == null) return false;

    final baseDate = DateTime.tryParse(proposal.dateKey) ?? DateTime.now();
    final tomorrowKey = DateFormat('yyyy-MM-dd')
        .format(baseDate.add(const Duration(days: 1)));

    for (final blockId in proposal.deferredBlockIds) {
      await _db.updateScheduleBlockStatus(
        id: blockId,
        status: 'pending',
        dateKey: tomorrowKey,
      );
    }

    final recoveryStart = DateTime.now().add(const Duration(minutes: 20));
    String? extId;
    if (_syncSystemCalendar) {
      extId = await calendarBridge.upsertEvent(
        title: proposal.recoveryBlockTitle,
        notes: 'Omni-Nook 能量自适应重排生成的喘息留白',
        startAt: recoveryStart,
        endAt: recoveryStart.add(
          Duration(minutes: proposal.recoveryDurationMin),
        ),
      );
    }

    await _db.upsertScheduleBlock(
      id: _uuid.v4(),
      dateKey: proposal.dateKey,
      title: proposal.recoveryBlockTitle,
      notes: '低电量守护 · 由虚拟伙伴自动为你预留',
      startAt: recoveryStart,
      durationMin: proposal.recoveryDurationMin,
      energyCost: 'low',
      flexibility: 'flexible',
      status: 'pending',
      externalCalendarEventId: extId,
    );
    return true;
  }

  Future<String?> syncBlockToSystemCalendar(ScheduleBlock block) async {
    final granted = await calendarBridge.hasPermission()
        ? true
        : await calendarBridge.requestPermission();
    if (!granted) return null;

    final base = DateTime.tryParse(block.dateKey) ?? DateTime.now();
    final start =
        block.startAt ?? DateTime(base.year, base.month, base.day, 10, 0);
    final eventId = await calendarBridge.upsertEvent(
      eventId: block.externalCalendarEventId,
      title: block.title,
      notes: block.notes.isNotEmpty
          ? block.notes
          : 'Omni-Nook 能量日程（耗能：${block.energyCost}）',
      startAt: start,
      endAt: start.add(Duration(minutes: block.durationMin)),
    );
    if (eventId != null) {
      await _db.updateScheduleBlockStatus(
        id: block.id,
        status: block.status,
        externalCalendarEventId: eventId,
      );
    }
    return eventId;
  }

  @override
  Future<void> evaluateTurn(
    ConversationEvalSnapshot snapshot,
    PluginRuntimeContext ctx,
  ) async {
    final text = snapshot.userText.trim();
    if (RegExp(r'(没睡好|好累|太累|头疼|电量低|不想动|好烦|排一下日程|调整一下日程)').hasMatch(text) &&
        RegExp(r'(日程|任务|汇报|开会|待办|安排|不想干)').hasMatch(text)) {
      await _handleProposeRebalance(<String, Object?>{
        'energy_level': 2,
        'mood_note': text.length > 24 ? '${text.substring(0, 24)}…' : text,
      }, ctx);
    }
  }

  @override
  StageCardNotice? mapBusMessageToCard(BusMessage message) {
    if (message.topic == BusTopics.scheduleProposed) {
      return StageCardNotice(
        id: message.id,
        title: '能量日程重排建议',
        subtitle: message.summary,
        type: StageNoticeType.scheduleProposal,
        actionLabel: '一键采纳',
        pluginId: pluginId,
        actionPayload: message.payload,
      );
    }
    return null;
  }

  static String energyLabel(int level) {
    return switch (level.clamp(1, 5)) {
      1 => '极低电量 · 需要温柔兜底',
      2 => '略感疲惫 · 轻装上阵',
      3 => '电量平稳 · 正常节奏',
      4 => '状态在线 · 适合推进',
      _ => '元气满满 · 火力全开',
    };
  }

  String _normalizeEnergyCost(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'low' || lower == 'medium' || lower == 'high') return lower;
    return 'medium';
  }

  String _normalizeFlexibility(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'fixed' || lower == 'flexible' || lower == 'optional') {
      return lower;
    }
    return 'flexible';
  }

  DateTime? _parseStartTime(String dateKey, String? hhmm) {
    if (hhmm == null || hhmm.trim().isEmpty) return null;
    final parts = hhmm.trim().split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    final base = DateTime.tryParse(dateKey);
    if (hour == null || minute == null || base == null) return null;
    return DateTime(
      base.year,
      base.month,
      base.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
  }
}
