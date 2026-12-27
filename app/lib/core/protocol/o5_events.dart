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

/// System prompt segment inside `session.init.payload.system.segments`.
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

/// OpenAI function-calling compatible tool schema in `session.init.payload.system.tools`.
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

/// `session.init` wrapped in `payload` (matching `SemanticV5Codec` in CPM-o-Desktop).
class O5SessionInitEvent extends O5ClientEvent {
  const O5SessionInitEvent({
    required this.segments,
    this.tools = const <O5ToolDefinition>[],
    this.inputMode = 'audio',
    this.mode = 'full_duplex',
    this.fcDuplex = true,
    this.generateAudio = true,
    this.decodingPolicy = 'constrained_decoding',
    this.checkpointProfileId,
    this.ttsPromptAudio,
  });

  final List<O5SystemSegment> segments;
  final List<O5ToolDefinition> tools;
  final String inputMode; // audio | omni
  final String mode;
  final bool fcDuplex;
  final bool generateAudio;
  final String? decodingPolicy;
  final String? checkpointProfileId;
  final O5AudioRef? ttsPromptAudio;

  @override
  String get type => 'session.init';

  @override
  Map<String, Object?> toWireJson() => <String, Object?>{
    'type': type,
    'payload': <String, Object?>{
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
      if (decodingPolicy != null && decodingPolicy!.isNotEmpty)
        'config': <String, Object?>{'decoding_policy': decodingPolicy},
      if (ttsPromptAudio != null) 'tts_prompt_audio': ttsPromptAudio!.toJson(),
    },
  };
}

/// `input.append` unit frame (16 kHz mono float32 LE base64 + optional JPEG frame + `force_listen`).
/// Note: top-level `input_id` MUST NOT be placed on wire; only inside `input`.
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
    'content': text,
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
    'content': result,
  };
}

/// Graceful close handshake (`session.close`).
class O5SessionCloseEvent extends O5ClientEvent {
  const O5SessionCloseEvent();

  @override
  String get type => 'session.close';

  @override
  Map<String, Object?> toWireJson() => <String, Object?>{'type': type};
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

  static String _extractStepsText(Object? stepsRaw) {
    if (stepsRaw is! List) return '';
    final buffer = StringBuffer();
    for (final item in stepsRaw) {
      if (item is Map && item['kind'] == 'text') {
        final t = item['text'];
        if (t is String) buffer.write(t);
      }
    }
    return buffer.toString();
  }

  static ({String name, Map<String, Object?> args})? _parseXmlToolCall(
    String fullText,
  ) {
    final fnMatch = RegExp(
      r'''<function\s+name=["']([^"']+)["'][^>]*>([\s\S]*?)</function>''',
      caseSensitive: false,
    ).firstMatch(fullText);
    if (fnMatch == null) {
      final openMatch = RegExp(
        r'''<function\s+name=["']([^"']+)["']''',
        caseSensitive: false,
      ).firstMatch(fullText);
      if (openMatch == null) return null;
      return (name: openMatch.group(1)!.trim(), args: <String, Object?>{});
    }
    final name = fnMatch.group(1)!.trim();
    final inner = fnMatch.group(2) ?? '';
    final args = <String, Object?>{};
    final paramRegex = RegExp(
      r'''<param\s+name=["']([^"']+)["'][^>]*>([\s\S]*?)</param>''',
      caseSensitive: false,
    );
    for (final m in paramRegex.allMatches(inner)) {
      final k = m.group(1)!.trim();
      final v = (m.group(2) ?? '').trim();
      args[k] = v;
    }
    return (name: name, args: args);
  }

  static O5ServerEvent parseJson(Map<String, Object?> json) {
    final type = json['type'] as String? ?? '';
    switch (type) {
      case 'session.ready':
      case 'session.created':
        return O5SessionReadyEvent(
          sessionId: json['session_id'] as String? ?? '',
        );
      case 'session.closed':
        final diagnostic = json['diagnostic'];
        final diagMessage = diagnostic is Map
            ? diagnostic['message'] as String?
            : null;
        return O5SessionClosedEvent(
          reason: json['reason'] as String? ?? '',
          message: diagMessage ?? (json['message'] as String?),
        );
      case 'session.queued':
      case 'session.queue_update':
      case 'session.queue_done':
        final phase = type == 'session.queued'
            ? 'queued'
            : (type == 'session.queue_update' ? 'update' : 'done');
        return O5SessionQueueEvent(
          phase: phase,
          position: (json['position'] as num?)?.toInt(),
          estimatedWaitSeconds: (json['estimated_wait_s'] as num?)?.toDouble(),
          queueLength: (json['queue_length'] as num?)?.toInt(),
        );
      case 'response.unit.started':
        return O5UnitStartedEvent(
          unitIndex: (json['unit_index'] as num?)?.toInt() ?? 0,
          inputId: json['input_id'] as String?,
        );
      case 'response.unit.committed':
        return O5UnitCommittedEvent(
          unitIndex: (json['unit_index'] as num?)?.toInt() ?? 0,
          inputId: json['input_id'] as String?,
        );
      case 'response.spoken.delta':
        final stepsText = _extractStepsText(json['steps']);
        final fallbackText = json['text'] as String? ?? '';
        return O5ResponseSpokenDeltaEvent(
          text: stepsText.isNotEmpty ? stepsText : fallbackText,
          audioBase64: json['audio'] as String?,
          unitIndex: (json['unit_index'] as num?)?.toInt(),
        );
      case 'response.output.delta':
        final kind = json['kind'] as String? ?? '';
        if (kind == 'audio') {
          final audio =
              (json['audio'] as String?) ?? (json['delta'] as String?);
          return O5ResponseSpokenDeltaEvent(
            text: '',
            audioBase64: audio,
            unitIndex: (json['unit_index'] as num?)?.toInt(),
          );
        }
        if (kind == 'text') {
          final text =
              (json['text'] as String?) ?? (json['delta'] as String?) ?? '';
          return O5ResponseSpokenDeltaEvent(
            text: text,
            unitIndex: (json['unit_index'] as num?)?.toInt(),
          );
        }
        return O5UnknownServerEvent(type: type, raw: json);
      case 'response.spoken.end':
        return O5ResponseSpokenEndEvent(
          reason: O5SpokenEndReason.fromWire(json['reason'] as String?),
          unitIndex: (json['unit_index'] as num?)?.toInt(),
        );
      case 'response.done':
        return const O5ResponseSpokenEndEvent(
          reason: O5SpokenEndReason.turnEos,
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
        final stepsDelta = _extractStepsText(json['steps']);
        final argsDelta = stepsDelta.isNotEmpty
            ? stepsDelta
            : (json['args_delta'] as String? ?? '');
        return O5ToolCallDeltaEvent(
          toolCallId: json['tool_call_id'] as String? ?? '',
          argsDelta: argsDelta,
        );
      case 'response.tool_call.done':
        final call = json['call'];
        String name = json['name'] as String? ?? '';
        String argsRaw = json['args_raw'] as String? ?? '{}';
        if (call is Map) {
          if (call['name'] is String) {
            name = call['name'] as String;
          }
          final rawArgs = call['arguments'];
          if (rawArgs is String) {
            argsRaw = rawArgs;
          } else if (rawArgs != null) {
            argsRaw = jsonEncode(rawArgs);
          }
        }
        // Fallback for ModelBest MiniCPM-o 5.5 XML `full_text` format:
        // `<function name="generate_daily_note"><param name="style_id">warm_letter</param></function>`
        if (name.isEmpty && json['full_text'] is String) {
          final parsed = _parseXmlToolCall(json['full_text'] as String);
          if (parsed != null) {
            name = parsed.name;
            argsRaw = jsonEncode(parsed.args);
          }
        }
        final error = json['error'];
        return O5ToolCallDoneEvent(
          toolCallId: json['tool_call_id'] as String? ?? '',
          name: name,
          argsRaw: argsRaw,
          error: error?.toString(),
        );
      case 'response.tool_call.abort':
        return O5ToolCallDoneEvent(
          toolCallId: json['tool_call_id'] as String? ?? '',
          name: '',
          argsRaw: '{}',
          error: (json['reason'] as String?) ?? 'aborted',
        );
      case 'response.interrupted':
      case 'input.speech_started':
        return const O5ServerInterruptEvent();
      case 'error':
        final err = json['error'];
        if (err is Map) {
          final code = err['code'] as String?;
          final message =
              (err['message'] as String?) ??
              (json['message'] as String?) ??
              err.toString();
          return O5ServerErrorEvent(message, code: code);
        }
        final message =
            (json['message'] as String?) ?? err?.toString() ?? 'Unknown error';
        return O5ServerErrorEvent(message, code: json['code'] as String?);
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

class O5SessionClosedEvent extends O5ServerEvent {
  const O5SessionClosedEvent({required this.reason, this.message});
  final String reason;
  final String? message;
}

class O5SessionQueueEvent extends O5ServerEvent {
  const O5SessionQueueEvent({
    required this.phase,
    this.position,
    this.estimatedWaitSeconds,
    this.queueLength,
  });

  final String phase; // queued | update | done
  final int? position;
  final double? estimatedWaitSeconds;
  final int? queueLength;
}

class O5UnitStartedEvent extends O5ServerEvent {
  const O5UnitStartedEvent({required this.unitIndex, this.inputId});
  final int unitIndex;
  final String? inputId;
}

class O5UnitCommittedEvent extends O5ServerEvent {
  const O5UnitCommittedEvent({required this.unitIndex, this.inputId});
  final int unitIndex;
  final String? inputId;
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
  const O5ServerErrorEvent(this.message, {this.code});
  final String message;
  final String? code;
}

class O5UnknownServerEvent extends O5ServerEvent {
  const O5UnknownServerEvent({required this.type, required this.raw});
  final String type;
  final Map<String, Object?> raw;
}
