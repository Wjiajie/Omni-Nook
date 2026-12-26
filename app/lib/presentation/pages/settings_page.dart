import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/avatar_models.dart';
import '../../storage/app_database.dart';
import '../providers/app_providers.dart';
import '../theme/nook_theme.dart';

/// Page 3: Grouped Settings (`docs/03-ui-ux-design.md` §3).
/// Companion customization, note preferences, model API Keys (Keychain/Keystore),
/// connectivity testing, and local data export/clear.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final TextEditingController _rtUrlCtrl;
  late final TextEditingController _rtKeyCtrl;
  late final TextEditingController _refVoiceCtrl;
  late final TextEditingController _sumUrlCtrl;
  late final TextEditingController _sumKeyCtrl;
  late final TextEditingController _sumModelCtrl;

  bool _testingConnection = false;
  StorageStats? _stats;

  @override
  void initState() {
    super.initState();
    final conn = ref.read(settingsControllerProvider).connection;
    _rtUrlCtrl = TextEditingController(text: conn.minicpmRealtimeUrl);
    _rtKeyCtrl = TextEditingController(text: conn.minicpmApiKey);
    _refVoiceCtrl = TextEditingController(text: conn.referenceVoicePath);
    _sumUrlCtrl = TextEditingController(text: conn.summaryLlmBaseUrl);
    _sumKeyCtrl = TextEditingController(text: conn.summaryLlmApiKey);
    _sumModelCtrl = TextEditingController(text: conn.summaryLlmModel);
    _refreshStats();
  }

  Future<void> _refreshStats() async {
    final stats = await ref.read(appDatabaseProvider).getStorageStats();
    if (mounted) {
      setState(() => _stats = stats);
    }
  }

  Future<void> _saveModelConfig() async {
    final next = ModelConnectionConfig(
      minicpmRealtimeUrl: _rtUrlCtrl.text.trim(),
      minicpmApiKey: _rtKeyCtrl.text.trim(),
      summaryLlmBaseUrl: _sumUrlCtrl.text.trim(),
      summaryLlmApiKey: _sumKeyCtrl.text.trim(),
      summaryLlmModel: _sumModelCtrl.text.trim(),
      referenceVoicePath: _refVoiceCtrl.text.trim(),
    );
    await ref.read(settingsControllerProvider.notifier).updateConnection(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('模型连接配置已安全保存至系统密钥库')));
  }

  Future<void> _testConnectivity() async {
    await _saveModelConfig();
    setState(() => _testingConnection = true);
    try {
      final config = ref.read(settingsControllerProvider).connection;
      final rtValid =
          config.minicpmRealtimeUrl.startsWith('ws://') ||
          config.minicpmRealtimeUrl.startsWith('wss://');
      final summaryResult = await ref
          .read(dailyNoteGeneratorProvider)
          .testSummaryLlmConnectivity(config);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '实时接口地址：${rtValid ? "格式有效" : "请以 wss:// 开头"}\n'
            '总结模型：${summaryResult.message}',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _testingConnection = false);
      }
    }
  }

  Future<void> _exportAllNotes() async {
    final markdown = await ref
        .read(appDatabaseProvider)
        .exportAllNotesAsMarkdown();
    await SharePlus.instance.share(
      ShareParams(text: markdown, subject: 'Omni-Nook 全部每日笔记导出.md'),
    );
  }

  Future<void> _confirmClearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: NookColors.surfaceCard,
        title: const Text('清空本地对话与笔记？'),
        content: const Text('此操作将永久删除本机 SQLite 中的所有通话流水、历史每日笔记及自定义文风，无法恢复。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: NookColors.dangerRed,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(appDatabaseProvider).clearAllUserData();
      await _refreshStats();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已清空全部本地对话与笔记记录')));
    }
  }

  @override
  void dispose() {
    _rtUrlCtrl.dispose();
    _rtKeyCtrl.dispose();
    _refVoiceCtrl.dispose();
    _sumUrlCtrl.dispose();
    _sumKeyCtrl.dispose();
    _sumModelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final styles =
        ref.watch(noteStylesStreamProvider).value ?? const <NoteStyle>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('设置', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: <Widget>[
          // ── 1. Companion Customization ───────────────────────────────────
          _SectionCard(
            title: '伙伴定制',
            subtitle: '选择启动默认虚拟形象与陪伴音色',
            children: <Widget>[
              SegmentedButton<AvatarSkinType>(
                segments: const <ButtonSegment<AvatarSkinType>>[
                  ButtonSegment<AvatarSkinType>(
                    value: AvatarSkinType.aura,
                    icon: Icon(Icons.blur_on_rounded),
                    label: Text('流动光晕'),
                  ),
                  ButtonSegment<AvatarSkinType>(
                    value: AvatarSkinType.pet,
                    icon: Icon(Icons.pets_rounded),
                    label: Text('可爱小动物'),
                  ),
                ],
                selected: <AvatarSkinType>{settings.defaultAvatar},
                onSelectionChanged: (Set<AvatarSkinType> selected) {
                  controller.setDefaultAvatar(selected.first);
                },
              ),
              const SizedBox(height: 14),
              const Text(
                '语音音色预设',
                style: TextStyle(fontSize: 13, color: Colors.white70),
              ),
              const SizedBox(height: 8),
              ...VoicePreset.builtins.map((VoicePreset preset) {
                final selected = settings.voicePresetId == preset.id;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: selected ? NookColors.listeningTeal : Colors.white38,
                  ),
                  title: Text(preset.name),
                  subtitle: Text(
                    preset.description,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Colors.white60,
                    ),
                  ),
                  onTap: () => controller.setVoicePreset(preset.id),
                );
              }),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('舞台下方展示轻字幕'),
                subtitle: const Text('通话中渐隐展示 1~2 行实时字幕'),
                value: settings.showLiveSubtitle,
                onChanged: controller.setShowLiveSubtitle,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── 2. Daily Note Preferences ────────────────────────────────────
          _SectionCard(
            title: '每日笔记偏好',
            subtitle: '默认总结文风与每日提醒时间',
            children: <Widget>[
              if (styles.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: styles.map((NoteStyle style) {
                    final selected = settings.defaultNoteStyleId == style.id;
                    return ChoiceChip(
                      label: Text(style.name),
                      selected: selected,
                      onSelected: (_) =>
                          controller.setDefaultNoteStyle(style.id),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('每日总结提醒'),
                subtitle: Text('提醒时间：每晚 ${settings.dailyReminderTime}'),
                value: settings.dailyReminderEnabled,
                onChanged: (bool value) =>
                    controller.setDailyReminder(enabled: value),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── 3. Model Connection & API Keys ───────────────────────────────
          _SectionCard(
            title: '模型连接与演示模式',
            subtitle: 'API Key 仅保存在设备 Keychain / Keystore，不入 SQLite',
            children: <Widget>[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('交互仿真演示模式 (Demo Mode)'),
                subtitle: const Text('未填写 API Key 时也能体验全双工打断、双形象律动与笔记生成'),
                value: settings.demoModeEnabled,
                onChanged: controller.setDemoMode,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _rtUrlCtrl,
                decoration: const InputDecoration(
                  labelText: 'MiniCPM-o 5.5 实时接口 (semantic-v5 WSS)',
                  hintText: 'wss://platform.modelbest.cn/v1/realtime?duplex=1',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _rtKeyCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'MiniCPM-o 5.5 API Key',
                  hintText: '输入面壁智能平台或自建服务密钥',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _refVoiceCtrl,
                decoration: const InputDecoration(
                  labelText: '参考音频路径（可选，零样本音色克隆）',
                  hintText: '服务端可读音频路径（可留空）',
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _sumUrlCtrl,
                decoration: const InputDecoration(
                  labelText: '每日笔记总结大模型 Base URL (OpenAI 兼容)',
                  hintText: 'https://api.openai.com/v1',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _sumKeyCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: '总结大模型 API Key'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _sumModelCtrl,
                decoration: const InputDecoration(
                  labelText: '总结模型名称',
                  hintText: 'gpt-4o-mini / deepseek-chat',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton(
                      key: const Key('settings_save_keys_btn'),
                      onPressed: _saveModelConfig,
                      child: const Text('保存配置'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _testingConnection ? null : _testConnectivity,
                      child: Text(_testingConnection ? '测试中…' : '测试连通性'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── 4. Local Data & Privacy ──────────────────────────────────────
          _SectionCard(
            title: '本地数据与隐私',
            subtitle: '所有对话与笔记默认仅存在本机 SQLite，离线可随时查阅',
            children: <Widget>[
              if (_stats != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '本地已存储：${_stats!.conversationCount} 次通话 · '
                    '${_stats!.messageCount} 条语音字幕 · '
                    '${_stats!.noteCount} 篇每日笔记 · '
                    '${_stats!.customStyleCount} 个自定义文风',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _exportAllNotes,
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('导出全部 Markdown'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: NookColors.dangerRed,
                        side: BorderSide(
                          color: NookColors.dangerRed.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: _confirmClearAllData,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('清空本地记录'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12.5, color: Colors.white60),
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
