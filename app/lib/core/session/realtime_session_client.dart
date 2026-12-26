import 'package:flutter/foundation.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/call_models.dart';
import '../protocol/o5_events.dart';

@immutable
class SessionInboundUpdate {
  const SessionInboundUpdate({
    this.connectionState,
    this.statusBanner,
    this.userTranscript,
    this.aiTextDelta,
    this.aiTurnFinished = false,
    this.aiPcmChunk,
    this.simulatedUserLevel,
    this.simulatedAiLevel,
    this.serverInterrupted = false,
    this.toolCall,
    this.errorMessage,
  });

  final CallConnectionState? connectionState;
  final String? statusBanner;
  final String? userTranscript;
  final String? aiTextDelta;
  final bool aiTurnFinished;
  final Uint8List? aiPcmChunk;
  final double? simulatedUserLevel;
  final double? simulatedAiLevel;
  final bool serverInterrupted;
  final O5ToolCallDoneEvent? toolCall;
  final String? errorMessage;
}

/// Unified interface shared by [SemanticV5SessionEngine] and [DemoSessionEngine].
abstract interface class RealtimeSessionClient {
  bool get isDemo;
  Stream<SessionInboundUpdate> get updates;

  Future<void> connect({
    required ModelConnectionConfig config,
    required List<O5SystemSegment> systemSegments,
    required List<O5ToolDefinition> tools,
  });

  Future<void> sendAudioUnit({
    required Uint8List pcm16Mono16k,
    bool forceListen = false,
    String? jpegFrameBase64,
  });

  Future<void> sendTextMessage(String text);

  Future<void> sendToolResult({
    required String toolCallId,
    required String result,
  });

  Future<void> triggerBargeIn();

  Future<void> disconnect();
}
