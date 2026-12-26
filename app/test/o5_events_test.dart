import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_nook/core/protocol/o5_events.dart';

void main() {
  group('semantic-v5 O5ClientEvent encoding', () {
    test(
      'encodes session.init with protocol_version 5 and system container',
      () {
        const event = O5SessionInitEvent(
          segments: <O5SystemSegment>[
            O5SystemTextSegment('你是 Omni-Nook 语音伙伴'),
            O5SystemAudioSegment(O5AudioPathRef('/voices/warm.wav')),
          ],
          tools: <O5ToolDefinition>[
            O5ToolDefinition(
              name: 'generate_daily_note',
              description: '整理今日笔记',
            ),
          ],
        );

        final decoded = jsonDecode(event.encode()) as Map<String, Object?>;
        expect(decoded['type'], 'session.init');
        expect(decoded['protocol_version'], '5');
        expect(decoded['mode'], 'full_duplex');
        expect(decoded['fc_duplex'], isTrue);
        expect(decoded['generate_audio'], isTrue);

        final system = decoded['system'] as Map<String, Object?>;
        final segments = system['segments'] as List<Object?>;
        expect(segments, hasLength(2));
        expect((segments.first as Map<String, Object?>)['kind'], 'text');
        expect((segments.last as Map<String, Object?>)['kind'], 'audio');
      },
    );

    test('encodes input.append with force_listen and video_frames', () {
      const event = O5InputAppendEvent(
        inputId: 'unit-7',
        audioBase64: 'AAAA',
        forceListen: true,
        videoFrames: <String>['JPEG_BASE64'],
      );

      final decoded = jsonDecode(event.encode()) as Map<String, Object?>;
      expect(decoded['type'], 'input.append');
      expect(decoded['input_id'], 'unit-7');
      final input = decoded['input'] as Map<String, Object?>;
      expect(input['audio_base64'], 'AAAA');
      expect(input['sample_rate'], 16000);
      expect(input['force_listen'], isTrue);
      expect(input['video_frames'], <String>['JPEG_BASE64']);
    });
  });

  group('semantic-v5 O5ServerEvent decoding', () {
    test('parses response.spoken.delta and response.spoken.end reasons', () {
      final delta = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.spoken.delta',
          'text': '嗨，我在听呢',
          'audio': 'AQID',
          'unit_index': 3,
        }),
      );
      expect(delta, isA<O5ResponseSpokenDeltaEvent>());
      final spoken = delta as O5ResponseSpokenDeltaEvent;
      expect(spoken.text, '嗨，我在听呢');
      expect(spoken.audioBase64, 'AQID');
      expect(spoken.unitIndex, 3);

      final slotEnd = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.spoken.end',
          'reason': 'slot_eos',
        }),
      ) as O5ResponseSpokenEndEvent;
      expect(slotEnd.isTurnComplete, isFalse);

      final turnEnd = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.spoken.end',
          'reason': 'turn_eos',
        }),
      ) as O5ResponseSpokenEndEvent;
      expect(turnEnd.isTurnComplete, isTrue);
    });

    test('parses tool_call.done including abort handling', () {
      final ok = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.tool_call.done',
          'tool_call_id': 'tc-1',
          'name': 'generate_daily_note',
          'args_raw': '{"style_id":"warm_letter"}',
        }),
      ) as O5ToolCallDoneEvent;
      expect(ok.isAborted, isFalse);
      expect(ok.name, 'generate_daily_note');

      final aborted = O5ServerEvent.parseRaw(
        jsonEncode(<String, Object?>{
          'type': 'response.tool_call.done',
          'tool_call_id': 'tc-2',
          'name': 'generate_daily_note',
          'args_raw': '',
          'error': 'aborted',
        }),
      ) as O5ToolCallDoneEvent;
      expect(aborted.isAborted, isTrue);
    });
  });
}
