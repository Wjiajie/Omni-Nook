import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/notes/daily_note_generator.dart';
import '../../core/plugins/nook_plugin_contract.dart';
import '../../presentation/providers/app_providers.dart';
import '../../presentation/theme/nook_theme.dart';
import '../../storage/app_database.dart';
import 'energy_schedule_plugin.dart';

/// Plugin 2 Dedicated UI: Energy-Aware Schedule Timeline + Optional System Calendar Sync.
class EnergySchedulePage extends ConsumerStatefulWidget {
  const EnergySchedulePage({super.key});

  @override
  ConsumerState<EnergySchedulePage> createState() => _EnergySchedulePageState();
}

class _EnergySchedulePageState extends ConsumerState<EnergySchedulePage> {
  final Uuid _uuid = const Uuid();
  late final String _todayKey = DailyNoteGenerator.todayDateKey();
  bool _syncEnabled = false;
  bool _rebalancing = false;

  @override
  void initState() {
    super.initState();
    _syncEnabled = ref.read(energySchedulePluginProvider).syncSystemCalendar;
  }

  Future<void> _setEnergyLevel(int level) async {
    await ref
        .read(appDatabaseProvider)
        .insertEnergyLog(
          id: _uuid.v4(),
          dateKey: _todayKey,
          level: level,
          moodNote: EnergySchedulePlugin.energyLabel(level),
        );
  }

  Future<void> _toggleSystemCalendarSync(bool next) async {
    final actual = await ref
        .read(energySchedulePluginProvider)
        .setSystemCalendarSyncEnabled(next);
    if (!mounted) return;
    setState(() => _syncEnabled = actual);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            actual
                ? '已开启系统日历同步：将读取忙闲并同步批准的时间块'
                : (next ? '未获得系统日历权限，继续使用内置能量时间轴' : '已关闭系统日历同步'),
          ),
        ),
      );
  }

  Future<void> _runQuickRebalance(int energyLevel) async {
    if (_rebalancing) return;
    setState(() => _rebalancing = true);
    try {
      final settings = ref.read(settingsControllerProvider);
      final stage = ref.read(stageControllerProvider);
      final ctx = PluginRuntimeContext(
        database: ref.read(appDatabaseProvider),
        agentBus: ref.read(agentBusProvider),
        llmClient: ref.read(llmProviderClientProvider),
        settings: settings,
        activeAvatar: stage.activeAvatar,
      );
      final res = await ref
          .read(pluginRegistryProvider)
          .dispatchToolCall(
            toolName: 'propose_energy_rebalance',
            argsRawJson: '{"energy_level":$energyLevel,"mood_note":"手动触发能量重排"}',
            ctx: ctx,
          );
      final proposalId = res.data['proposalId'] as String?;
      if (proposalId != null) {
        await ref
            .read(energySchedulePluginProvider)
            .applyRebalanceProposal(proposalId);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(res.spokenAck)));
    } finally {
      if (mounted) setState(() => _rebalancing = false);
    }
  }

  Future<void> _openCreateBlockDialog() async {
    final titleCtrl = TextEditingController();
    final timeCtrl = TextEditingController(text: '14:00');
    var energyCost = 'medium';
    var flexibility = 'flexible';
    var durationMin = 45;

    final ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, void Function(void Function()) setLocal) {
            return AlertDialog(
              title: const Text('新增能量时间块'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextField(
                      key: const Key('schedule_block_title_field'),
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: '事项标题',
                        hintText: '例如：下午方案汇报 / 下楼买咖啡',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: timeCtrl,
                      decoration: const InputDecoration(
                        labelText: '开始时间（可选 HH:mm）',
                        hintText: '14:30',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '耗能等级',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children:
                          const <(String, String)>[
                            ('low', '低耗能'),
                            ('medium', '中耗能'),
                            ('high', '高耗能'),
                          ].map(((String, String) item) {
                            return ChoiceChip(
                              label: Text(item.$2),
                              selected: energyCost == item.$1,
                              onSelected: (_) =>
                                  setLocal(() => energyCost = item.$1),
                            );
                          }).toList(),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '弹性程度',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children:
                          const <(String, String)>[
                            ('fixed', '刚性必做'),
                            ('flexible', '弹性可挪'),
                            ('optional', '可选'),
                          ].map(((String, String) item) {
                            return ChoiceChip(
                              label: Text(item.$2),
                              selected: flexibility == item.$1,
                              onSelected: (_) =>
                                  setLocal(() => flexibility = item.$1),
                            );
                          }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        const Text('时长：'),
                        Expanded(
                          child: Slider(
                            min: 15,
                            max: 120,
                            divisions: 7,
                            value: durationMin.toDouble(),
                            label: '$durationMin 分钟',
                            onChanged: (double v) =>
                                setLocal(() => durationMin = v.round()),
                          ),
                        ),
                        Text('${durationMin}m'),
                      ],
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
                  key: const Key('schedule_block_save_btn'),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('加入今日日程'),
                ),
              ],
            );
          },
        );
      },
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      DateTime? startAt;
      final parts = timeCtrl.text.trim().split(':');
      if (parts.length == 2) {
        final h = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final now = DateTime.now();
        if (h != null && m != null) {
          startAt = DateTime(
            now.year,
            now.month,
            now.day,
            h.clamp(0, 23),
            m.clamp(0, 59),
          );
        }
      }
      await ref
          .read(appDatabaseProvider)
          .upsertScheduleBlock(
            id: _uuid.v4(),
            dateKey: _todayKey,
            title: titleCtrl.text.trim(),
            startAt: startAt,
            durationMin: durationMin,
            energyCost: energyCost,
            flexibility: flexibility,
          );
    }
    titleCtrl.dispose();
    timeCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final energyAsync = ref.watch(todayEnergyLogStreamProvider);
    final blocksAsync = ref.watch(todayScheduleBlocksStreamProvider);

    final currentLevel = energyAsync.asData?.value?.level ?? 3;

    return Scaffold(
      appBar: AppBar(
        title: const Text('能量自适应日程'),
        actions: <Widget>[
          IconButton(
            key: const Key('schedule_add_block_btn'),
            tooltip: '新增时间块',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: _openCreateBlockDialog,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          // ── Energy Battery Card ──────────────────────────────────────────
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.battery_charging_full_rounded,
                        color: currentLevel <= 2
                            ? palette.accentWarm
                            : palette.accentPrimary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '今日身心电量 · $currentLevel / 5',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      FilledButton.tonalIcon(
                        key: const Key('schedule_rebalance_btn'),
                        onPressed: _rebalancing
                            ? null
                            : () => _runQuickRebalance(currentLevel),
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                        label: const Text('按电量重排'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    EnergySchedulePlugin.energyLabel(currentLevel),
                    style: TextStyle(
                      fontSize: 13,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: List<Widget>.generate(5, (int idx) {
                      final lvl = idx + 1;
                      final active = lvl <= currentLevel;
                      final color = currentLevel <= 2
                          ? palette.accentWarm
                          : palette.accentPrimary;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: idx < 4 ? 8 : 0),
                          child: InkWell(
                            key: Key('energy_level_btn_$lvl'),
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _setEnergyLevel(lvl),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              height: 36,
                              decoration: BoxDecoration(
                                color: active ? color : palette.surfaceElevated,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active ? color : palette.borderSubtle,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '$lvl',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: active
                                      ? palette.onAccentPrimary
                                      : palette.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          // ── Optional System Calendar Bridge Toggle (Plan S1) ─────────────
          Card(
            child: SwitchListTile(
              key: const Key('schedule_system_calendar_switch'),
              secondary: Icon(
                Icons.calendar_month_rounded,
                color: palette.accentPrimary,
              ),
              title: const Text('同步手机系统日历（可选）'),
              subtitle: const Text('开启后可读取系统日历忙闲防撞车，并支持将时间块一键写入系统日历提醒'),
              value: _syncEnabled,
              onChanged: _toggleSystemCalendarSync,
            ),
          ),

          const SizedBox(height: 16),
          Text(
            '今日弹性时间块（$_todayKey）',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),

          blocksAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (Object err, StackTrace _) => Text('加载失败：$err'),
            data: (List<ScheduleBlock> blocks) {
              if (blocks.isEmpty) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      '今天还没有排程。你可以直接对虚拟宠物说“下午两点要开方案会，我今天有点累”，它会结合电量帮你弹性排好。',
                      style: TextStyle(
                        color: palette.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                );
              }

              return Column(
                children: blocks.map((ScheduleBlock block) {
                  final done = block.status == 'completed';
                  final costColor = switch (block.energyCost) {
                    'high' => palette.accentCoral,
                    'low' => palette.accentPrimary,
                    _ => palette.accentWarm,
                  };
                  final costLabel = switch (block.energyCost) {
                    'high' => '高耗能',
                    'low' => '低耗能',
                    _ => '中耗能',
                  };
                  final flexLabel = switch (block.flexibility) {
                    'fixed' => '刚性',
                    'optional' => '可选',
                    _ => '弹性',
                  };
                  final timeStr = block.startAt != null
                      ? DateFormat('HH:mm').format(block.startAt!)
                      : '弹性时段';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: Checkbox(
                        value: done,
                        onChanged: (bool? v) {
                          ref
                              .read(appDatabaseProvider)
                              .updateScheduleBlockStatus(
                                id: block.id,
                                status: v == true ? 'completed' : 'pending',
                              );
                        },
                      ),
                      title: Text(
                        block.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          decoration: done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            _ScheduleBadge(
                              label: '$timeStr · ${block.durationMin}m',
                              color: palette.textSecondary,
                            ),
                            _ScheduleBadge(label: costLabel, color: costColor),
                            _ScheduleBadge(
                              label: flexLabel,
                              color: palette.accentViolet,
                            ),
                            if (block.externalCalendarEventId != null)
                              _ScheduleBadge(
                                label: '已同步系统日历',
                                color: palette.accentPrimary,
                              ),
                          ],
                        ),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (String action) async {
                          if (action == 'sync') {
                            final id = await ref
                                .read(energySchedulePluginProvider)
                                .syncBlockToSystemCalendar(block);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    id != null ? '已写入手机系统日历' : '需要日历权限才可同步',
                                  ),
                                ),
                              );
                            }
                          } else if (action == 'defer') {
                            final tomorrow = DateFormat('yyyy-MM-dd').format(
                              DateTime.now().add(const Duration(days: 1)),
                            );
                            await ref
                                .read(appDatabaseProvider)
                                .updateScheduleBlockStatus(
                                  id: block.id,
                                  status: 'pending',
                                  dateKey: tomorrow,
                                );
                          } else if (action == 'delete') {
                            await ref
                                .read(appDatabaseProvider)
                                .deleteScheduleBlock(block.id);
                          }
                        },
                        itemBuilder: (_) => const <PopupMenuEntry<String>>[
                          PopupMenuItem<String>(
                            value: 'sync',
                            child: Text('写入系统日历'),
                          ),
                          PopupMenuItem<String>(
                            value: 'defer',
                            child: Text('顺延到明天'),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            child: Text('删除'),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ScheduleBadge extends StatelessWidget {
  const _ScheduleBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
