import '../core/bus/agent_bus.dart';
import '../core/plugins/plugin_registry.dart';
import '../domain/models/call_models.dart';

/// DuFlex multimodal output router (`docs/04-duflex-reference-guide.md` §3.3):
/// Keeps spoken channel short and warm, while routing long structured outputs,
/// plugin proposals, and presence state transitions to non-intrusive stage cards.
class OutputRouter {
  StageCardNotice? mapBusMessageToCard(
    BusMessage message, {
    NookPluginRegistry? pluginRegistry,
  }) {
    final pluginCard = pluginRegistry?.mapBusMessageToCard(message);
    if (pluginCard != null) return pluginCard;

    switch (message.topic) {
      case BusTopics.noteCompleted:
        final title = message.payload['title'] as String? ?? '今日手帐';
        final styleName = message.payload['styleName'] as String? ?? '';
        final dateKey = message.payload['dateKey'] as String?;
        return StageCardNotice(
          id: message.id,
          title: '今日小结已整理好',
          subtitle: styleName.isNotEmpty ? '《$title》 · $styleName' : '《$title》',
          type: StageNoticeType.noteReady,
          actionLabel: '查看笔记',
          noteDateKey: dateKey,
          pluginId: 'scrapbook_journal',
        );
      case BusTopics.noteFailed:
        return StageCardNotice(
          id: message.id,
          title: '手帐整理暂未完成',
          subtitle: message.summary,
          type: StageNoticeType.error,
          pluginId: 'scrapbook_journal',
        );
      case BusTopics.presenceAutoDisconnected:
        return StageCardNotice(
          id: message.id,
          title: '本轮交流已结束 · 自动断开省流',
          subtitle: message.summary,
          type: StageNoticeType.info,
        );
      case BusTopics.sessionReconnecting:
        return StageCardNotice(
          id: message.id,
          title: '连接波动，正在自动重连',
          subtitle: message.summary,
          type: StageNoticeType.reconnecting,
        );
      default:
        return null;
    }
  }
}
