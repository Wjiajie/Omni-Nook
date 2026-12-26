import 'package:flutter_test/flutter_test.dart';
import 'package:omni_nook/core/bus/agent_bus.dart';
import 'package:omni_nook/domain/models/call_models.dart';
import 'package:omni_nook/duflex/output_router.dart';

void main() {
  group('AgentBus priority and anti-loop protection', () {
    test('routes messages by topic and priority threshold', () async {
      final bus = AgentBus();
      addTearDown(bus.dispose);

      final highEvents = <BusMessage>[];
      final sub = bus
          .onTopic(BusTopics.noteCompleted, minPriority: BusPriority.high)
          .listen(highEvents.add);
      addTearDown(sub.cancel);

      bus.publish(
        BusMessage(
          id: '1',
          topic: BusTopics.noteCompleted,
          priority: BusPriority.low,
          summary: '低优先级忽略',
          source: 'brain',
        ),
      );
      bus.publish(
        BusMessage(
          id: '2',
          topic: BusTopics.noteCompleted,
          priority: BusPriority.high,
          summary: '今日笔记已生成',
          source: 'brain',
          payload: const <String, Object?>{'title': '晚风来信'},
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(highEvents, hasLength(1));
      expect(highEvents.first.id, '2');

      final card = OutputRouter().mapBusMessageToCard(highEvents.first);
      expect(card, isNotNull);
      expect(card!.type, StageNoticeType.noteReady);
      expect(card.actionLabel, '查看笔记');
    });

    test('drops cyclic messages when hop reaches maxHop', () {
      final bus = AgentBus();
      addTearDown(bus.dispose);

      var msg = BusMessage(
        id: 'loop-1',
        topic: 'test.loop',
        summary: '循环测试',
        source: 'cerebellum',
        maxHop: 2,
      );

      expect(bus.publish(msg), isTrue); // hop 0
      msg = msg.nextHop();
      expect(bus.publish(msg), isTrue); // hop 1
      msg = msg.nextHop();
      expect(bus.publish(msg), isFalse); // hop 2 == maxHop -> dropped
      expect(bus.droppedLoopCount, 1);
    });
  });
}
