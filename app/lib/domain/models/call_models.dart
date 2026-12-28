import 'package:flutter/foundation.dart';

enum CallConnectionState { idle, connecting, connected, reconnecting, error }

/// Zero-dial pet presence modes replacing traditional phone-call UI.
enum PresenceMode {
  /// Pet is resting/napping locally: 0 microphone capture, 0 cloud cost.
  resting('小憩未连线'),

  /// Short-pet (tap): open-ended continuous full-duplex conversation until user stops.
  continuousDialogue('持续对话'),

  /// Long-pet (long press): local VAD + 500ms pre-roll + adaptive cadence auto-end.
  smartAutoEnd('智能感应');

  const PresenceMode(this.label);

  final String label;
}

/// Fine-grained visual/connection phase so users always know whether dialogue
/// is live, locally sensing (0 cloud cost), auto-closing, or disconnected.
enum PresencePhase {
  disconnected('已断开 · 0消耗'),
  sensingLocal('本地感应中 · 0云消耗'),
  connecting('正在唤醒连线…'),
  activeLive('实时对话中'),
  autoClosing('即将自动断开省流'),
  reconnecting('波动重连中…'),
  error('连接异常');

  const PresencePhase(this.label);

  final String label;

  bool get isCloudConnected =>
      this == PresencePhase.connecting ||
      this == PresencePhase.activeLive ||
      this == PresencePhase.autoClosing ||
      this == PresencePhase.reconnecting;
}

enum AudioRouteKind {
  speaker('扬声器'),
  earpiece('听筒'),
  bluetooth('蓝牙耳机'),
  wired('有线耳机');

  const AudioRouteKind(this.label);

  final String label;
}

enum TranscriptRole {
  user('user'),
  assistant('assistant'),
  systemEvent('system_event');

  const TranscriptRole(this.wireValue);

  final String wireValue;

  static TranscriptRole fromWire(String raw) {
    return TranscriptRole.values.firstWhere(
      (e) => e.wireValue == raw,
      orElse: () => TranscriptRole.systemEvent,
    );
  }
}

@immutable
class TranscriptEntry {
  const TranscriptEntry({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    this.hadCameraFrame = false,
  });

  final String id;
  final TranscriptRole role;
  final String text;
  final DateTime createdAt;
  final bool hadCameraFrame;
}

enum StageNoticeType {
  info,
  noteReady,
  scrapbookMoment,
  scheduleProposal,
  memoryUpdated,
  reconnecting,
  error,
}

/// Non-intrusive top card notice inspired by `CPM-o Desktop` (`card.ts`).
@immutable
class StageCardNotice {
  const StageCardNotice({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type,
    this.actionLabel,
    this.noteDateKey,
    this.pluginId,
    this.actionPayload = const <String, Object?>{},
  });

  final String id;
  final String title;
  final String subtitle;
  final StageNoticeType type;
  final String? actionLabel;
  final String? noteDateKey;
  final String? pluginId;
  final Map<String, Object?> actionPayload;
}
