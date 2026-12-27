import 'package:flutter/foundation.dart';

import '../../domain/models/call_models.dart';
import '../../domain/models/provider_models.dart';
import '../cache/prompt_cache_optimizer.dart';
import '../protocol/o5_events.dart';

@immutable
class SessionInboundUpdate {
  const SessionInboundUpdate({
    this.connectionState,
    this.readyForMedia = false,
    this.statusBanner,
    this.userTranscript,
    this.aiTextDelta,
    this.aiTurnFinished = false,
    this.aiPcmChunk,
    this.serverInterrupted = false,
    this.toolCall,
    this.usageMetrics,
    this.errorMessage,
  });

  final CallConnectionState? connectionState;
  final bool readyForMedia;
  final String? statusBanner;
  final String? userTranscript;
  final String? aiTextDelta;
  final bool aiTurnFinished;
  final Uint8List? aiPcmChunk;
  final bool serverInterrupted;
  final O5ToolCallDoneEvent? toolCall;
  final CacheUsageMetrics? usageMetrics;
  final String? errorMessage;
}

/// Unified realtime full-duplex contract implemented by every voice provider
/// (Google Gemini Live, Doubao Volcengine V3, MiniCPM-o semantic-v5, etc.).
abstract interface class RealtimeSessionClient {
  AiProviderId get providerId;
  int get preferredInputSampleRate;
  int get preferredOutputSampleRate;
  int get audioUnitChunkBytes;

  /// Whether the provider requires fixed-rate audio chunks even during silence
  /// to keep its full-duplex turn clock advancing (e.g. MiniCPM-o `semantic-v5`).
  bool get requiresContinuousAudioClock;
  Stream<SessionInboundUpdate> get updates;

  Future<void> connect({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required List<O5ToolDefinition> tools,
    bool enablePromptCaching = true,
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
