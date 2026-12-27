import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_nook/core/protocol/o5_events.dart';

void main() {
  group('semantic-v5 O5ClientEvent encoding', () {
    test('wraps session.init in payload with protocol_version 5 and decoding_policy', () {
      const event = O5SessionInitEvent(
        segments: <O5SystemSegment>[
          O5SystemTextSegment('你是 Omni-Nook 语音伙伴'),
          O5SystemAudioSegment(O5AudioPathRef('/voices/warm.wav')),
        ],
        tools: <O5ToolDefinition>[
          O5ToolDefinition(name: 'generate_daily_note', description: '整理今日笔记'),
        ],
      );

      final decoded = jsonDecode(event.encode()) as Map<String, Object?>;
      expect(decoded['type'], 'session.init');
      expect(decoded.containsKey('protocol_version'), isFalse);

      final payload = decoded['payload']! as Map<String, Object?>;
      expect(payload['protocol_version'], '5');
      expect(payload['input_mode'], 'audio');
      expect(payload['mode'], 'full_duplex');
      expect(payload['fc_duplex'], isTrue);
      expect(payload['generate_audio'], isTrue);

      final config = payload['config']! as Map<String, Object?>;
      expect(config['decoding_policy'], 'constrained_decoding');

      final system = payload['system']! as Map<String, Object?>;
      final segments = system['segments']! as List<Object?>;
      expect(segments, hasLength(2));
      expect((segments.first! as Map<String, Object?>)['kind'], 'text');
      expect((segments.last! as Map<String, Object?>)['kind'], 'audio');
    });

    test('encodes input.append without top-level input_id', () {
      const event = O5InputAppendEvent(
        inputId: 'unit_007',
        audioBase64: 'AAAA',
        forceListen: true,
        videoFrames: <String>['JPEG_BASE64'],
      );

      final decoded = jsonDecode(event.encode()) as Map<String, Object?>;
      expect(decoded['type'], 'input.append');
      expect(decoded.containsKey('input_id'), isFalse);

      final input = decoded['input']! as Map<String, Object?>;
      expect(input['input_id'], 'unit_007');
      expect(input['audio_base64'], 'AAAA');
      expect(input['sample_rate'], 16000);
      expect(input['force_listen'], isTrue);
      expect(input['video_frames'], <String>['JPEG_BASE64']);
    });

    test(
      'encodes standalone_event, tool_result with content, and session.close',
      () {
        const standalone = O5InputStandaloneEvent(
          text: '帮我记一下',
          eventId: 'typed-1',
        );
        expect(jsonDecode(standalone.encode()), <String, Object?>{
          'type': 'input.standalone_event',
          'content': '帮我记一下',
          'event_id': 'typed-1',
        });

        const toolResult = O5InputToolResultEvent(
          toolCallId: 'tc-9',
          result: 'ok',
        );
        expect(jsonDecode(toolResult.encode()), <String, Object?>{
          'type': 'input.tool_result',
          'tool_call_id': 'tc-9',
          'content': 'ok',
        });

        expect(
          jsonDecode(const O5SessionCloseEvent().encode()),
          <String, Object?>{'type': 'session.close'},
        );
      },
    );
  });

  group('semantic-v5 O5ServerEvent decoding', () {
    test('parses response.spoken.delta from steps and text fallback', () {
      final fromSteps = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.spoken.delta',
          'steps': <Map<String, Object?>>[
            <String, Object?>{'kind': 'pending'},
            <String, Object?>{'kind': 'text', 'text': '嗨，'},
            <String, Object?>{'kind': 'text', 'text': '我在听呢'},
          ],
          'audio': 'AQID',
          'unit_index': 3,
        }),
      );
      expect(fromSteps, isA<O5ResponseSpokenDeltaEvent>());
      final spoken = fromSteps as O5ResponseSpokenDeltaEvent;
      expect(spoken.text, '嗨，我在听呢');
      expect(spoken.audioBase64, 'AQID');
      expect(spoken.unitIndex, 3);

      final outputAudio = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.output.delta',
          'kind': 'audio',
          'delta': 'AAAA',
        }),
      ) as O5ResponseSpokenDeltaEvent;
      expect(outputAudio.audioBase64, 'AAAA');

      final slotEnd = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.spoken.end',
          'reason': 'slot_eos',
        }),
      ) as O5ResponseSpokenEndEvent;
      expect(slotEnd.isTurnComplete, isFalse);

      final turnDone = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{'type': 'response.done'}),
      ) as O5ResponseSpokenEndEvent;
      expect(turnDone.isTurnComplete, isTrue);
    });

    test('parses lifecycle, queue, unit ack, and error code events', () {
      final closed = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'session.closed',
          'reason': 'session_failed',
          'diagnostic': <String, Object?>{'message': 'init payload invalid'},
        }),
      ) as O5SessionClosedEvent;
      expect(closed.reason, 'session_failed');
      expect(closed.message, 'init payload invalid');

      final queued = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'session.queued',
          'position': 2,
          'estimated_wait_s': 6.5,
          'queue_length': 3,
        }),
      ) as O5SessionQueueEvent;
      expect(queued.phase, 'queued');
      expect(queued.position, 2);
      expect(queued.estimatedWaitSeconds, 6.5);
      expect(queued.queueLength, 3);

      final started = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.unit.started',
          'unit_index': 0,
          'input_id': 'unit_001',
        }),
      ) as O5UnitStartedEvent;
      expect(started.unitIndex, 0);
      expect(started.inputId, 'unit_001');

      final committed = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.unit.committed',
          'unit_index': 0,
        }),
      ) as O5UnitCommittedEvent;
      expect(committed.unitIndex, 0);
      expect(committed.inputId, isNull);

      final err = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'error',
          'error': <String, Object?>{
            'code': 'invalid_api_key',
            'message': 'API 密钥无效或已停用',
          },
        }),
      ) as O5ServerErrorEvent;
      expect(err.code, 'invalid_api_key');
      expect(err.message, 'API 密钥无效或已停用');
    });

    test('parses nested call object and abort in tool_call events', () {
      final nested = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.tool_call.done',
          'tool_call_id': 'tc-1',
          'call': <String, Object?>{
            'name': 'generate_daily_note',
            'arguments': <String, Object?>{'style_id': 'warm_letter'},
          },
        }),
      ) as O5ToolCallDoneEvent;
      expect(nested.isAborted, isFalse);
      expect(nested.name, 'generate_daily_note');
      expect(jsonDecode(nested.argsRaw), <String, Object?>{
        'style_id': 'warm_letter',
      });

      final aborted = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.tool_call.abort',
          'tool_call_id': 'tc-2',
          'reason': 'interrupted',
        }),
      ) as O5ToolCallDoneEvent;
      expect(aborted.isAborted, isTrue);
      expect(aborted.error, 'interrupted');

      final xmlTool = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.tool_call.done',
          'tool_call_id': 'tc_000001',
          'full_text': '<function name="generate_daily_note"><param name="style_id">warm_letter</param></function>',
        }),
      ) as O5ToolCallDoneEvent;
      expect(xmlTool.isAborted, isFalse);
      expect(xmlTool.name, 'generate_daily_note');
      expect(jsonDecode(xmlTool.argsRaw), <String, Object?>{
        'style_id': 'warm_letter',
      });
    });
  });
}
