import 'dart:async';

import 'package:flutter/foundation.dart';

/// Priority tiers matching `OpenBMB/CPM-o-Desktop` (`packages/protocol/src/bus.ts`).
enum BusPriority {
  low(0),
  normal(1),
  high(2),
  urgent(3);

  const BusPriority(this.value);
  final int value;
}

/// Decoupled foreground-background message envelope.
/// Large payloads are persisted in SQLite and referenced via [bodyRef].
@immutable
class BusMessage {
  BusMessage({
    required this.id,
    required this.topic,
    required this.summary,
    required this.source,
    this.priority = BusPriority.normal,
    this.bodyRef,
    this.sessionId,
    this.payload = const <String, Object?>{},
    this.maxHop = defaultMaxHop,
    this.hop = 0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  static const int defaultMaxHop = 6;

  final String id;
  final String topic;
  final BusPriority priority;
  final String summary;
  final String? bodyRef;
  final String source; // cerebellum | brain | sub-agent | ui
  final String? sessionId;
  final Map<String, Object?> payload;
  final int maxHop;
  final int hop;
  final DateTime createdAt;

  BusMessage nextHop({String? newSource, String? newTopic}) {
    return BusMessage(
      id: id,
      topic: newTopic ?? topic,
      summary: summary,
      source: newSource ?? source,
      priority: priority,
      bodyRef: bodyRef,
      sessionId: sessionId,
      payload: payload,
      maxHop: maxHop,
      hop: hop + 1,
      createdAt: createdAt,
    );
  }
}

/// Well-known Omni-Nook internal bus topics.
abstract final class BusTopics {
  static const String noteGenerateRequested = 'note.generate.requested';
  static const String noteGenerating = 'note.generating';
  static const String noteCompleted = 'note.completed';
  static const String noteFailed = 'note.failed';
  static const String sessionReconnecting = 'session.reconnecting';
  static const String sessionConnected = 'session.connected';
  static const String toolCallRequested = 'tool.call.requested';
  static const String pluginStateChanged = 'plugin.state.changed';
  static const String memoryUpdated = 'plugin.memory.updated';
  static const String petSoulUpdated = 'plugin.memory.pet_soul_updated';
  static const String scrapbookMomentCaptured = 'plugin.scrapbook.moment';
  static const String scheduleProposed = 'plugin.schedule.proposed';
  static const String scheduleUpdated = 'plugin.schedule.updated';
  static const String presenceAutoDisconnected = 'presence.auto_disconnected';
}

/// Asynchronous event bus decoupling millisecond voice/animation loop from
/// second/minute background tasks (daily note generation, Phase 2 ACP Bridge).
class AgentBus {
  final StreamController<BusMessage> _controller =
      StreamController<BusMessage>.broadcast();
  final List<BusMessage> _recentLedger = <BusMessage>[];
  int _droppedLoopCount = 0;

  Stream<BusMessage> get stream => _controller.stream;
  List<BusMessage> get recentLedger =>
      List<BusMessage>.unmodifiable(_recentLedger);
  int get droppedLoopCount => _droppedLoopCount;

  /// Publishes [message] unless anti-loop protection (`hop >= maxHop`) triggers.
  bool publish(BusMessage message) {
    if (_controller.isClosed) {
      return false;
    }
    if (message.hop >= message.maxHop) {
      _droppedLoopCount += 1;
      return false;
    }
    _recentLedger.add(message);
    if (_recentLedger.length > 60) {
      _recentLedger.removeAt(0);
    }
    _controller.add(message);
    return true;
  }

  Stream<BusMessage> onTopic(
    String topic, {
    BusPriority minPriority = BusPriority.low,
  }) {
    return _controller.stream.where(
      (msg) => msg.topic == topic && msg.priority.value >= minPriority.value,
    );
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}
