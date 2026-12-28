import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/plugins/nook_plugin_contract.dart';
import '../../plugins/memory/memory_soul_page.dart';
import '../../plugins/memory/memory_soul_plugin.dart';
import '../../plugins/schedule/energy_schedule_page.dart';
import '../../plugins/schedule/energy_schedule_plugin.dart';
import '../../plugins/scrapbook/scrapbook_plugin.dart';
import '../pages/daily_notes_page.dart';
import '../providers/app_providers.dart';
import '../theme/nook_theme.dart';

/// Bottom sheet "Plugin Hub (插件百宝箱)" where users hot-toggle Agent plugins
/// and inspect/open each plugin's dedicated UI.
class PluginHubSheet extends ConsumerWidget {
  const PluginHubSheet({super.key});

  IconData _iconFor(String pluginId) {
    return switch (pluginId) {
      MemorySoulPlugin.pluginId => Icons.psychology_alt_rounded,
      ScrapbookPlugin.pluginId => Icons.auto_stories_rounded,
      EnergySchedulePlugin.pluginId => Icons.battery_charging_full_rounded,
      _ => Icons.extension_rounded,
    };
  }

  void _openPluginPage(BuildContext context, String pluginId) {
    Navigator.of(context).pop();
    final Widget? page = switch (pluginId) {
      MemorySoulPlugin.pluginId => const MemorySoulPage(),
      ScrapbookPlugin.pluginId => const DailyNotesPage(),
      EnergySchedulePlugin.pluginId => const EnergySchedulePage(),
      _ => null,
    };
    if (page != null) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.nookPalette;
    final registry = ref.watch(pluginRegistryProvider);
    final enabledStates = ref.watch(pluginEnabledStatesProvider);
    final plugins = registry.allPlugins;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.textMuted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Icon(Icons.extension_rounded, color: palette.accentPrimary),
                const SizedBox(width: 8),
                Text(
                  'Nook 插件百宝箱',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '开启插件后，虚拟宠物会自动感知其能力并在对话中自主决定是否调用；关闭后立刻卸载。',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: plugins.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int index) {
                  final NookPlugin plugin = plugins[index];
                  final id = plugin.manifest.id;
                  final enabled =
                      enabledStates[id] ?? plugin.manifest.defaultEnabled;
                  final tools = plugin.buildAgentTools();
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: enabled
                            ? palette.accentPrimary.withValues(alpha: 0.45)
                            : palette.borderSubtle,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color:
                                    (enabled
                                            ? palette.accentPrimary
                                            : palette.textMuted)
                                        .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _iconFor(id),
                                color: enabled
                                    ? palette.accentPrimary
                                    : palette.textMuted,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    plugin.manifest.name,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    plugin.manifest.tagline,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              key: Key('plugin_toggle_$id'),
                              value: enabled,
                              onChanged: plugin.manifest.canDisable || !enabled
                                  ? (bool next) => ref
                                        .read(
                                          pluginEnabledStatesProvider.notifier,
                                        )
                                        .togglePlugin(id, next)
                                  : null,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'Agent 能力：${tools.where((t) => t.exposeToRealtimeVoice).map((t) => t.name).join(" · ")}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.textMuted,
                                ),
                              ),
                            ),
                            if (enabled)
                              TextButton.icon(
                                key: Key('plugin_open_$id'),
                                onPressed: () => _openPluginPage(context, id),
                                icon: const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 15,
                                ),
                                label: const Text('打开'),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  minimumSize: const Size(0, 32),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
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
