import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Audio reference in `session.init` segments (aligned with OpenBMB/CPM-o-Desktop `o5-events.ts`).
@immutable
sealed class O5AudioRef {
  const O5AudioRef();
  Map<String, Object?> toJson();
}

class O5AudioPathRef extends O5AudioRef {
  const O5AudioPathRef(this.filePath);

  final String filePath;

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'source': 'path',
    'file_path': filePath,
  };
}

class O5AudioBase64WavRef extends O5AudioRef {
  const O5AudioBase64WavRef(this.data);

  final String data;

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'source': 'base64',
    'format': 'wav',
    'data': data,
  };
}

/// System prompt segment inside `session.init.system.segments`.
@immutable
sealed class O5SystemSegment {
  const O5SystemSegment();
  Map<String, Object?> toJson();
}

class O5SystemTextSegment extends O5SystemSegment {
  const O5SystemTextSegment(this.text);

  final String text;

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'kind': 'text',
    'text': text,
  };
}

class O5SystemAudioSegment extends O5SystemSegment {
  const O5SystemAudioSegment(this.audio);

  final O5AudioRef audio;

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'kind': 'audio',
    'audio': audio.toJson(),
  };
}

/// OpenAI function-calling compatible tool schema in `session.init.system.tools`.
@immutable
class O5ToolDefinition {
  const O5ToolDefinition({
    required this.name,
    this.description,
    this.strict,
    this.parameters,
  });

  final String name;
  final String? description;
  final bool? strict;
  final Map<String, Object?>? parameters;

  Map<String, Object?> toJson() => <String, Object?>{
    'type': 'function',
    'function': <String, Object?>{
      'name': name,
      if (description != null) 'description': description,
      if (strict != null) 'strict': strict,
      if (parameters != null) 'parameters': parameters,
    },
  };
}

// ─────────────────────────────────────────────────────────────
// Client -> Server events (semantic-v5)
// ─────────────────────────────────────────────────────────────

@immutable
sealed class O5ClientEvent {
  const O5ClientEvent();
  String get type;
  Map<String, Object?> toWireJson();
  String encode() => jsonEncode(toWireJson());
}

/// `session.init` (protocol_version: '5').
class O5SessionInitEvent extends O5ClientEvent {
  const O5SessionInitEvent({
    required this.segments,
    this.tools = const <O5ToolDefinition>[],
    this.inputMode = 'omni',
    this.mode = 'full_duplex',
    this.fcDuplex = true,
    this.generateAudio = true,
    this.checkpointProfileId,
    this.ttsPromptAudio,
  });

  final List<O5SystemSegment> segments;
  final List<O5ToolDefinition> tools;
  final String inputMode; // audio | omni
  final String mode;
  final bool fcDuplex;
  final bool generateAudio;
  final String? checkpointProfileId;
  final O5AudioRef? ttsPromptAudio;

  @override
  String get type => 'session.init';

  @override
  Map<String, Object?> toWireJson() => <String, Object?>{
    'type': type,
    'protocol_version': '5',
    'input_mode': inputMode,
    if (checkpointProfileId != null && checkpointProfileId!.isNotEmpty)
      'checkpoint_profile_id': checkpointProfileId,
    'mode': mode,
    'fc_duplex': fcDuplex,
    'generate_audio': generateAudio,
    'system': <String, Object?>{
      'segments': segments.map((s) => s.toJson()).toList(),
      'tools': tools.map((t) => t.toJson()).toList(),
    },
    if (ttsPromptAudio != null) 'tts_prompt_audio': ttsPromptAudio!.toJson(),
  };
}

/// `input.append` unit frame (16kHz mono audio chunk + optional JPEG frame + barge-in force_listen).
class O5InputAppendEvent extends O5ClientEvent {
  const O5InputAppendEvent({
    required this.inputId,
    required this.audioBase64,
    this.sampleRate = 16000,
    this.forceListen,
    this.videoFrames,
  });

  final String inputId;
  final String audioBase64;
  final int sampleRate;
  final bool? forceListen;
  final List<String>? videoFrames;

  @override
  String get type => 'input.append';

  @override
  Map<String, Object?> toWireJson() => <String, Object?>{
    'type': type,
    'input_id': inputId,
    'input': <String, Object?>{
      'input_id': inputId,
      'audio_base64': audioBase64,
      'sample_rate': sampleRate,
      if (forceListen != null) 'force_listen': forceListen,
      if (videoFrames != null && videoFrames!.isNotEmpty)
        'video_frames': videoFrames,
    },
  };
}

enum O5StandaloneOrigin { typed, prompt, progress, notice }

/// Standalone text / event injection mid-stream (`input.standalone_event`).
class O5InputStandaloneEvent extends O5ClientEvent {
  const O5InputStandaloneEvent({
    required this.text,
    this.origin = O5StandaloneOrigin.typed,
    this.eventId,
  });

  final String text;
  final O5StandaloneOrigin origin;
  final String? eventId;

  @override
  String get type => 'input.standalone_event';

  @override
  Map<String, Object?> toWireJson() => <String, Object?>{
    'type': type,
    'text': text,
    'origin': origin.name,
    'event_id':
        eventId ?? '${origin.name}-${DateTime.now().millisecondsSinceEpoch}',
  };
}

/// Tool call result callback (`input.tool_result`).
class O5InputToolResultEvent extends O5ClientEvent {
  const O5InputToolResultEvent({
    required this.toolCallId,
    required this.result,
  });

  final String toolCallId;
  final String result;

  @override
  String get type => 'input.tool_result';

  @override
  Map<String, Object?> toWireJson() => <String, Object?>{
    'type': type,
    'tool_call_id': toolCallId,
    'result': result,
  };
}

// ─────────────────────────────────────────────────────────────
// Server -> Client events (semantic-v5)
// ─────────────────────────────────────────────────────────────

enum O5SpokenEndReason {
  turnEos('turn_eos'),
  slotEos('slot_eos'),
  listen('listen'),
  ttsPad('tts_pad'),
  slotEnd('slot_end'),
  unknown('unknown');

  const O5SpokenEndReason(this.wireValue);

  final String wireValue;

  static O5SpokenEndReason fromWire(String? raw) {
    return O5SpokenEndReason.values.firstWhere(
      (e) => e.wireValue == raw,
      orElse: () => O5SpokenEndReason.unknown,
    );
  }
}

@immutable
sealed class O5ServerEvent {
  const O5ServerEvent();

  static O5ServerEvent parseJson(Map<String, Object?> json) {
    final type = json['type'] as String? ?? '';
    switch (type) {
      case 'session.ready':
      case 'session.created':
        return O5SessionReadyEvent(
          sessionId: json['session_id'] as String? ?? '',
        );
      case 'response.spoken.delta':
        return O5ResponseSpokenDeltaEvent(
          text: json['text'] as String? ?? '',
          audioBase64: json['audio'] as String?,
          unitIndex: (json['unit_index'] as num?)?.toInt(),
        );
      case 'response.spoken.end':
        return O5ResponseSpokenEndEvent(
          reason: O5SpokenEndReason.fromWire(json['reason'] as String?),
          unitIndex: (json['unit_index'] as num?)?.toInt(),
        );
      case 'response.transcript.user':
      case 'input.transcript':
        return O5UserTranscriptEvent(
          text: json['text'] as String? ?? '',
          isFinal: json['is_final'] as bool? ?? true,
        );
      case 'response.tool_call.begin':
        return O5ToolCallBeginEvent(
          toolCallId: json['tool_call_id'] as String? ?? '',
          name: json['name'] as String? ?? '',
        );
      case 'response.tool_call.delta':
        return O5ToolCallDeltaEvent(
          toolCallId: json['tool_call_id'] as String? ?? '',
          argsDelta: json['args_delta'] as String? ?? '',
        );
      case 'response.tool_call.done':
        return O5ToolCallDoneEvent(
          toolCallId: json['tool_call_id'] as String? ?? '',
          name: json['name'] as String? ?? '',
          argsRaw: json['args_raw'] as String? ?? '{}',
          error: json['error'] as String?,
        );
      case 'response.interrupted':
      case 'input.speech_started':
        return const O5ServerInterruptEvent();
      case 'error':
        final err = json['error'];
        final message = err is Map<String, Object?>
            ? (err['message'] as String? ?? err.toString())
            : (json['message'] as String? ??
                  err?.toString() ??
                  'Unknown error');
        return O5ServerErrorEvent(message);
      default:
        return O5UnknownServerEvent(type: type, raw: json);
    }
  }

  static O5ServerEvent parseRaw(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is Map<String, Object?>) {
      return parseJson(decoded);
    }
    return const O5ServerErrorEvent('Malformed non-object JSON event');
  }
}

class O5SessionReadyEvent extends O5ServerEvent {
  const O5SessionReadyEvent({required this.sessionId});
  final String sessionId;
}

class O5ResponseSpokenDeltaEvent extends O5ServerEvent {
  const O5ResponseSpokenDeltaEvent({
    required this.text,
    this.audioBase64,
    this.unitIndex,
  });

  final String text;
  final String? audioBase64;
  final int? unitIndex;
}

class O5ResponseSpokenEndEvent extends O5ServerEvent {
  const O5ResponseSpokenEndEvent({required this.reason, this.unitIndex});

  final O5SpokenEndReason reason;
  final int? unitIndex;

  bool get isTurnComplete => reason == O5SpokenEndReason.turnEos;
  bool get isListeningUnit => reason == O5SpokenEndReason.listen;
}

class O5UserTranscriptEvent extends O5ServerEvent {
  const O5UserTranscriptEvent({required this.text, this.isFinal = true});
  final String text;
  final bool isFinal;
}

class O5ToolCallBeginEvent extends O5ServerEvent {
  const O5ToolCallBeginEvent({required this.toolCallId, required this.name});
  final String toolCallId;
  final String name;
}

class O5ToolCallDeltaEvent extends O5ServerEvent {
  const O5ToolCallDeltaEvent({
    required this.toolCallId,
    required this.argsDelta,
  });
  final String toolCallId;
  final String argsDelta;
}

class O5ToolCallDoneEvent extends O5ServerEvent {
  const O5ToolCallDoneEvent({
    required this.toolCallId,
    required this.name,
    required this.argsRaw,
    this.error,
  });

  final String toolCallId;
  final String name;
  final String argsRaw;
  final String? error;

  bool get isAborted => error != null && error!.isNotEmpty;
}

class O5ServerInterruptEvent extends O5ServerEvent {
  const O5ServerInterruptEvent();
}

class O5ServerErrorEvent extends O5ServerEvent {
  const O5ServerErrorEvent(this.message);
  final String message;
}

class O5UnknownServerEvent extends O5ServerEvent {
  const O5UnknownServerEvent({required this.type, required this.raw});
  final String type;
  final Map<String, Object?> raw;
}
