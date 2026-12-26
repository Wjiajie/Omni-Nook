import 'package:flutter/foundation.dart';

enum CallConnectionState { idle, connecting, connected, reconnecting, error }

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

enum StageNoticeType { info, noteReady, reconnecting, error }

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
  });

  final String id;
  final String title;
  final String subtitle;
  final StageNoticeType type;
  final String? actionLabel;
  final String? noteDateKey;
}
