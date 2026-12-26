import '../core/bus/agent_bus.dart';
import '../domain/models/call_models.dart';

/// DuFlex multimodal output router (`docs/04-duflex-reference-guide.md` §3.3):
/// Keeps spoken channel short and warm, while routing long structured outputs
/// and connection states to non-intrusive top UI cards.
class OutputRouter {
  StageCardNotice? mapBusMessageToCard(BusMessage message) {
    switch (message.topic) {
      case BusTopics.noteCompleted:
        final title = message.payload['title'] as String? ?? '今日对话笔记';
        final styleName = message.payload['styleName'] as String? ?? '';
        final dateKey = message.payload['dateKey'] as String?;
        return StageCardNotice(
          id: message.id,
          title: '今日小结已整理好',
          subtitle: styleName.isNotEmpty ? '《$title》 · $styleName' : '《$title》',
          type: StageNoticeType.noteReady,
          actionLabel: '查看笔记',
          noteDateKey: dateKey,
        );
      case BusTopics.noteFailed:
        return StageCardNotice(
          id: message.id,
          title: '笔记整理暂未完成',
          subtitle: message.summary,
          type: StageNoticeType.error,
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
