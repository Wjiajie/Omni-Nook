import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_nook/core/session/doubao_binary_protocol.dart';
import 'package:omni_nook/core/session/doubao_realtime_session_engine.dart';
import 'package:omni_nook/core/session/realtime_session_client.dart';
import 'package:omni_nook/domain/models/call_models.dart';

Uint8List _buildServerFrame({
  required int messageType,
  required int eventId,
  required int serialization,
  required int compression,
  String? sessionId,
  required List<int> payload,
}) {
  Uint8List uint32BE(int v) {
    final bd = ByteData(4)..setUint32(0, v, Endian.big);
    return bd.buffer.asUint8List();
  }

  final compressed = compression == DoubaoBinaryProtocol.compressionGzip
      ? gzip.encode(payload)
      : payload;

  final builder = BytesBuilder(copy: false)
    ..add(<int>[
      (DoubaoBinaryProtocol.protocolVersion << 4) |
          DoubaoBinaryProtocol.headerSizeUnits,
      (messageType << 4) | DoubaoBinaryProtocol.flagHasEvent,
      (serialization << 4) | compression,
      0x00,
    ])
    ..add(uint32BE(eventId));

  if (sessionId != null) {
    final sidBytes = utf8.encode(sessionId);
    builder
      ..add(uint32BE(sidBytes.length))
      ..add(sidBytes);
  }
  builder
    ..add(uint32BE(compressed.length))
    ..add(compressed);
  return builder.takeBytes();
}

void main() {
  group('DoubaoBinaryProtocol encoding & decoding', () {
    test('encodes StartSession JSON event with gzip and 4-byte header', () {
      final frame = DoubaoBinaryProtocol.encodeJsonEvent(
        eventId: DoubaoBinaryProtocol.evtStartSession,
        sessionId: 'sid-123',
        payload: <String, Object?>{
          'dialog': <String, Object?>{'bot_name': 'Omni-Nook'},
        },
      );

      expect(frame[0], 0x11); // v1, header=4 bytes
      expect((frame[1] >> 4) & 0x0F, DoubaoBinaryProtocol.clientFullRequest);
      expect(frame[1] & 0x0F, DoubaoBinaryProtocol.flagHasEvent);
      expect((frame[2] >> 4) & 0x0F, DoubaoBinaryProtocol.serializationJson);
      expect(frame[2] & 0x0F, DoubaoBinaryProtocol.compressionGzip);

      final decodedEventId = ByteData.sublistView(frame)
          .getUint32(4, Endian.big);
      expect(decodedEventId, DoubaoBinaryProtocol.evtStartSession);
    });

    test('encodes audio task frame and decodes server JSON + ACK audio', () {
      final audioFrame = DoubaoBinaryProtocol.encodeAudioTask(
        sessionId: 'sid-abc',
        pcm16Mono16k: Uint8List.fromList(<int>[0, 1, 2, 3, 4, 5]),
      );
      expect(
        (audioFrame[1] >> 4) & 0x0F,
        DoubaoBinaryProtocol.clientAudioOnlyRequest,
      );

      final chatRaw = _buildServerFrame(
        messageType: DoubaoBinaryProtocol.serverFullResponse,
        eventId: DoubaoBinaryProtocol.svrChatResponse,
        serialization: DoubaoBinaryProtocol.serializationJson,
        compression: DoubaoBinaryProtocol.compressionGzip,
        sessionId: 'sid-abc',
        payload: utf8.encode(jsonEncode(<String, Object?>{'content': '你好！'})),
      );
      final chatDecoded = DoubaoBinaryProtocol.decodeServerFrame(chatRaw);
      expect(chatDecoded, isNotNull);
      expect(chatDecoded!.eventId, DoubaoBinaryProtocol.svrChatResponse);
      expect(chatDecoded.sessionId, 'sid-abc');
      expect(chatDecoded.jsonPayload?['content'], '你好！');

      final ttsRaw = _buildServerFrame(
        messageType: DoubaoBinaryProtocol.serverAck,
        eventId: DoubaoBinaryProtocol.svrTtsResponse,
        serialization: DoubaoBinaryProtocol.serializationNone,
        compression: DoubaoBinaryProtocol.compressionNone,
        sessionId: 'sid-abc',
        payload: <int>[10, 0, 20, 0],
      );
      final ttsDecoded = DoubaoBinaryProtocol.decodeServerFrame(ttsRaw);
      expect(ttsDecoded, isNotNull);
      expect(ttsDecoded!.audioBytes, Uint8List.fromList(<int>[10, 0, 20, 0]));
    });

    test('maps decoded Doubao events in DoubaoRealtimeSessionEngine', () async {
      final engine = DoubaoRealtimeSessionEngine();
      addTearDown(engine.dispose);

      final updates = <SessionInboundUpdate>[];
      final sub = engine.updates.listen(updates.add);
      addTearDown(sub.cancel);

      engine
        ..processDecodedFrameForTest(
          const DoubaoDecodedFrame(
            messageType: DoubaoBinaryProtocol.serverFullResponse,
            eventId: DoubaoBinaryProtocol.svrSessionStarted,
          ),
        )
        ..processDecodedFrameForTest(
          DoubaoDecodedFrame(
            messageType: DoubaoBinaryProtocol.serverAck,
            eventId: DoubaoBinaryProtocol.svrTtsResponse,
            audioBytes: Uint8List.fromList(<int>[5, 0, 6, 0]),
          ),
        )
        ..processDecodedFrameForTest(
          const DoubaoDecodedFrame(
            messageType: DoubaoBinaryProtocol.serverFullResponse,
            eventId: DoubaoBinaryProtocol.svrChatResponse,
            jsonPayload: <String, Object?>{'content': '我在听呢'},
          ),
        )
        ..processDecodedFrameForTest(
          const DoubaoDecodedFrame(
            messageType: DoubaoBinaryProtocol.serverFullResponse,
            eventId: DoubaoBinaryProtocol.svrAsrInfo,
          ),
        );

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(
        updates.any(
          (SessionInboundUpdate e) =>
              e.connectionState == CallConnectionState.connected &&
              e.readyForMedia,
        ),
        isTrue,
      );
      expect(
        updates.any(
          (SessionInboundUpdate e) =>
              e.aiPcmChunk != null && e.aiPcmChunk!.length == 4,
        ),
        isTrue,
      );
      expect(
        updates.any((SessionInboundUpdate e) => e.aiTextDelta == '我在听呢'),
        isTrue,
      );
      expect(
        updates.any((SessionInboundUpdate e) => e.serverInterrupted),
        isTrue,
      );
    });
  });
}
