import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/models/avatar_models.dart';
import '../../domain/models/provider_models.dart';
import '../../storage/app_database.dart';
import '../providers/app_providers.dart';
import '../theme/nook_theme.dart';

/// Page 3: Extensible Multi-Provider Settings (`docs/03-ui-ux-design.md` §3).
/// - Defaults to sharing one API provider for both realtime voice & daily notes.
/// - Optionally unlocks an independent provider/model for daily notes.
/// - Surfaces shared prompt-caching & silence-gate cost controls + live hit-rate metrics.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final TextEditingController _rtUrlCtrl = TextEditingController();
  final TextEditingController _rtModelCtrl = TextEditingController();
  final TextEditingController _rtKeyCtrl = TextEditingController();
  final TextEditingController _rtAppIdCtrl = TextEditingController();
  final TextEditingController _rtAccessKeyCtrl = TextEditingController();
  final TextEditingController _rtResourceIdCtrl = TextEditingController();
  final TextEditingController _refVoiceCtrl = TextEditingController();
  final TextEditingController _llmUrlCtrl = TextEditingController();
  final TextEditingController _llmModelCtrl = TextEditingController();

  // Separate daily-note provider fields (visible when toggle is enabled)
  final TextEditingController _noteUrlCtrl = TextEditingController();
  final TextEditingController _noteKeyCtrl = TextEditingController();
  final TextEditingController _noteModelCtrl = TextEditingController();

  AiProviderId? _loadedActiveProvider;
  AiProviderId? _loadedNoteProvider;
  bool _testingConnection = false;
  StorageStats? _stats;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsControllerProvider);
    _syncPrimaryFields(settings.activeRealtimeConfig);
    _syncNoteFields(settings.profileOf(settings.noteProvider));
    _refreshStats();
  }

  void _syncPrimaryFields(ProviderProfileConfig profile) {
    _loadedActiveProvider = profile.providerId;
    _rtUrlCtrl.text = profile.realtimeUrl;
    _rtModelCtrl.text = profile.realtimeModel;
    _rtKeyCtrl.text = profile.apiKey;
    _rtAppIdCtrl.text = profile.realtimeAppId;
    _rtAccessKeyCtrl.text = profile.realtimeAccessKey;
    _rtResourceIdCtrl.text = profile.realtimeResourceId;
    _refVoiceCtrl.text = profile.referenceVoicePath;
    _llmUrlCtrl.text = profile.llmBaseUrl;
    _llmModelCtrl.text = profile.llmModel;
  }

  void _syncNoteFields(ProviderProfileConfig profile) {
    _loadedNoteProvider = profile.providerId;
    _noteUrlCtrl.text = profile.llmBaseUrl;
    _noteKeyCtrl.text = profile.apiKey;
    _noteModelCtrl.text = profile.llmModel;
  }

  Future<void> _refreshStats() async {
    final stats = await ref.read(appDatabaseProvider).getStorageStats();
    if (mounted) {
      setState(() => _stats = stats);
    }
  }

  Future<void> _persistCurrentForms() async {
    final controller = ref.read(settingsControllerProvider.notifier);
    final settings = ref.read(settingsControllerProvider);

    final activeId = settings.activeProvider;
    final activeBase = settings.profileOf(activeId);
    await controller.updateProviderProfile(
      activeBase.copyWith(
        apiKey: _rtKeyCtrl.text.trim(),
        realtimeUrl: _rtUrlCtrl.text.trim(),
        realtimeModel: _rtModelCtrl.text.trim(),
        llmBaseUrl: _llmUrlCtrl.text.trim(),
        llmModel: _llmModelCtrl.text.trim(),
        realtimeAppId: _rtAppIdCtrl.text.trim(),
        realtimeAccessKey: _rtAccessKeyCtrl.text.trim(),
        realtimeResourceId: _rtResourceIdCtrl.text.trim(),
        referenceVoicePath: _refVoiceCtrl.text.trim(),
      ),
    );

    if (settings.useSeparateNoteProvider) {
      final noteId = settings.noteProvider;
      final noteBase = ref.read(settingsControllerProvider).profileOf(noteId);
      await controller.updateProviderProfile(
        noteBase.copyWith(
          apiKey: _noteKeyCtrl.text.trim(),
          llmBaseUrl: _noteUrlCtrl.text.trim(),
          llmModel: _noteModelCtrl.text.trim(),
        ),
      );
    }
  }

  Future<void> _switchActiveProvider(AiProviderId next) async {
    await _persistCurrentForms();
    await ref.read(settingsControllerProvider.notifier).setActiveProvider(next);
    final profile = ref.read(settingsControllerProvider).profileOf(next);
    if (mounted) {
      setState(() => _syncPrimaryFields(profile));
    }
  }

  Future<void> _switchNoteProvider(AiProviderId next) async {
    await _persistCurrentForms();
    await ref.read(settingsControllerProvider.notifier).setNoteProvider(next);
    final profile = ref.read(settingsControllerProvider).profileOf(next);
    if (mounted) {
      setState(() => _syncNoteFields(profile));
    }
  }

  Future<void> _saveModelConfig() async {
    await _persistCurrentForms();
    if (!mounted) return;
    final activeDesc = ref
        .read(settingsControllerProvider)
        .activeRealtimeConfig
        .descriptor;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${activeDesc.displayName} 配置已安全保存至系统密钥库')),
    );
  }

  Future<void> _testConnectivity() async {
    await _persistCurrentForms();
    setState(() => _testingConnection = true);
    try {
      final settings = ref.read(settingsControllerProvider);
      final rtConfig = settings.activeRealtimeConfig;
      final noteConfig = settings.effectiveNoteConfig;

      final rtCheck = rtConfig.hasRealtimeCredentials
          ? '凭证与 WSS 地址格式就绪'
          : (rtConfig.providerId == AiProviderId.doubao
                ? '缺少 App ID 或 Access Key'
                : '请先填写 API Key');

      final noteResult = await ref
          .read(dailyNoteGeneratorProvider)
          .testConnectivity(noteConfig);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '实时语音 (${rtConfig.descriptor.shortName})：$rtCheck\n'
            '每日笔记 LLM：${noteResult.message}',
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
    _rtModelCtrl.dispose();
    _rtKeyCtrl.dispose();
    _rtAppIdCtrl.dispose();
    _rtAccessKeyCtrl.dispose();
    _rtResourceIdCtrl.dispose();
    _refVoiceCtrl.dispose();
    _llmUrlCtrl.dispose();
    _llmModelCtrl.dispose();
    _noteUrlCtrl.dispose();
    _noteKeyCtrl.dispose();
    _noteModelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final styles =
        ref.watch(noteStylesStreamProvider).value ?? const <NoteStyle>[];
    final lastMetrics = ref.watch(lastCacheMetricsProvider);

    // Keep text fields synced if async hydration completes after initState.
    if (_loadedActiveProvider != settings.activeProvider) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _syncPrimaryFields(settings.activeRealtimeConfig));
        }
      });
    }
    if (_loadedNoteProvider != settings.noteProvider) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(
            () => _syncNoteFields(settings.profileOf(settings.noteProvider)),
          );
        }
      });
    }

    final activeProfile = settings.activeRealtimeConfig;
    final activeDesc = activeProfile.descriptor;
    final noteDesc = AiProviderRegistry.of(settings.noteProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('设置', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: <Widget>[
          // ── 1. Multi-Provider Real API Configuration ─────────────────────
          _SectionCard(
            title: '模型服务商与密钥',
            subtitle: '默认语音通话与每日笔记共用同一家 API；密钥仅存系统 Keychain / Keystore',
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AiProviderRegistry.realtimeProviders.map((
                  AiProviderDescriptor desc,
                ) {
                  final selected = desc.id == settings.activeProvider;
                  return ChoiceChip(
                    key: Key('provider_chip_${desc.id.storageKey}'),
                    label: Text(desc.displayName),
                    selected: selected,
                    onSelected: (_) => _switchActiveProvider(desc.id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: NookColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      activeDesc.apiKeyPortalHint,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.white70,
                      ),
                    ),
                    if (activeDesc.networkHint.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        '网络：${activeDesc.networkHint}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: NookColors.warmAmber,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('settings_primary_api_key_field'),
                controller: _rtKeyCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: activeDesc.id == AiProviderId.doubao
                      ? '火山方舟 ARK API Key（每日笔记 / 备用 Key）'
                      : '${activeDesc.displayName} API Key（语音与笔记共用）',
                  hintText: activeDesc.apiKeyHint,
                ),
              ),
              if (activeDesc.id == AiProviderId.doubao) ...<Widget>[
                const SizedBox(height: 12),
                TextField(
                  controller: _rtAppIdCtrl,
                  decoration: const InputDecoration(
                    labelText: '豆包实时语音 App ID (X-Api-App-ID)',
                    hintText: '火山引擎语音控制台获取',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _rtAccessKeyCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: '豆包实时语音 Access Key (X-Api-Access-Key)',
                    hintText: '留空时自动尝试使用上方 ARK API Key',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _rtResourceIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Resource ID (X-Api-Resource-Id)',
                    hintText: 'volc.speech.dialog',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _rtModelCtrl,
                decoration: InputDecoration(
                  labelText: '实时语音模型 / 资源 ID',
                  hintText: activeDesc.defaultRealtimeModel,
                ),
              ),
              if (activeDesc.realtimeModelSuggestions.length > 1) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: activeDesc.realtimeModelSuggestions.map((String m) {
                    return ActionChip(
                      label: Text(m, style: const TextStyle(fontSize: 11.5)),
                      onPressed: () => setState(() => _rtModelCtrl.text = m),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _llmModelCtrl,
                decoration: InputDecoration(
                  labelText: '每日笔记 LLM 模型名',
                  hintText: activeDesc.defaultLlmModel,
                ),
              ),
              if (activeDesc.llmModelSuggestions.length > 1) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: activeDesc.llmModelSuggestions.map((String m) {
                    return ActionChip(
                      label: Text(m, style: const TextStyle(fontSize: 11.5)),
                      onPressed: () => setState(() => _llmModelCtrl.text = m),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  '高级端点地址配置',
                  style: TextStyle(fontSize: 13.5, color: Colors.white70),
                ),
                children: <Widget>[
                  TextField(
                    controller: _rtUrlCtrl,
                    decoration: const InputDecoration(
                      labelText: '实时 WebSocket 地址',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _llmUrlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'LLM API Base URL',
                    ),
                  ),
                  if (activeDesc.id == AiProviderId.minicpm) ...<Widget>[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _refVoiceCtrl,
                      decoration: const InputDecoration(
                        labelText: '参考音频路径（可选）',
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
              const Divider(height: 24, color: NookColors.borderSubtle),

              // ── Optional Independent Note Provider Toggle ─────────────────
              SwitchListTile(
                key: const Key('settings_separate_note_provider_switch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('每日笔记使用独立模型'),
                subtitle: Text(
                  settings.useSeparateNoteProvider
                      ? '当前单独使用：${noteDesc.displayName}'
                      : '当前与实时语音共用：${activeDesc.displayName}',
                ),
                value: settings.useSeparateNoteProvider,
                onChanged: (bool enabled) async {
                  await _persistCurrentForms();
                  await controller.setUseSeparateNoteProvider(enabled);
                  if (enabled && mounted) {
                    final noteProfile = ref
                        .read(settingsControllerProvider)
                        .profileOf(
                          ref.read(settingsControllerProvider).noteProvider,
                        );
                    setState(() => _syncNoteFields(noteProfile));
                  }
                },
              ),
              if (settings.useSeparateNoteProvider) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AiProviderRegistry.noteLlmProviders.map((
                    AiProviderDescriptor desc,
                  ) {
                    return ChoiceChip(
                      key: Key('note_provider_chip_${desc.id.storageKey}'),
                      label: Text(desc.shortName),
                      selected: desc.id == settings.noteProvider,
                      onSelected: (_) => _switchNoteProvider(desc.id),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteUrlCtrl,
                  decoration: InputDecoration(
                    labelText: '${noteDesc.displayName} Base URL',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteKeyCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: '${noteDesc.displayName} API Key',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteModelCtrl,
                  decoration: InputDecoration(
                    labelText: '${noteDesc.displayName} 模型名',
                    hintText: noteDesc.defaultLlmModel,
                  ),
                ),
              ],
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

          // ── 2. Prompt Caching & Cost Optimization ────────────────────────
          _SectionCard(
            title: '缓存命中率与降费优化',
            subtitle: '按服务商自动注入前缀缓存、显式缓存句柄复用与静音门控省流',
            children: <Widget>[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('提示词前缀与显式缓存复用'),
                subtitle: const Text(
                  'Google 自动启用 slidingWindow 压缩与 cachedContents；豆包自动走 Responses 前缀缓存',
                ),
                value: settings.enablePromptCaching,
                onChanged: controller.setEnablePromptCaching,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('语音静音门控省流'),
                subtitle: const Text('静音超过 1.6s 后自动降频保活，减少无效音频 Token 消耗'),
                value: settings.enableSilenceGate,
                onChanged: controller.setEnableSilenceGate,
              ),
              if (lastMetrics != null) ...<Widget>[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: NookColors.listeningTeal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: NookColors.listeningTeal.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    '最近统计：${lastMetrics.toReadableSummary()}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: NookColors.listeningTeal,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),

          // ── 3. Companion Customization ───────────────────────────────────
          _SectionCard(
            title: '伙伴定制',
            subtitle: '选择启动默认虚拟形象与当前服务商音色',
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
              if (activeDesc.voiceOptions.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                Text(
                  '${activeDesc.displayName} 音色选择',
                  style: const TextStyle(fontSize: 13, color: Colors.white70),
                ),
                const SizedBox(height: 8),
                ...activeDesc.voiceOptions.map((AiVoiceOption preset) {
                  final selected = activeProfile.realtimeVoice == preset.id;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: selected
                          ? NookColors.listeningTeal
                          : Colors.white38,
                    ),
                    title: Text(preset.name),
                    subtitle: Text(
                      preset.description,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.white60,
                      ),
                    ),
                    onTap: () =>
                        controller.setVoiceForActiveProvider(preset.id),
                  );
                }),
              ],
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

          // ── 4. Daily Note Preferences ────────────────────────────────────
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

          // ── 5. Local Data & Privacy ──────────────────────────────────────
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
