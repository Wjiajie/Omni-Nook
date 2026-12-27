import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Decoded frame emitted by Volcengine Doubao Realtime Speech V3 binary WebSocket.
class DoubaoDecodedFrame {
  const DoubaoDecodedFrame({
    required this.messageType,
    required this.eventId,
    this.sessionId,
    this.errorCode,
    this.jsonPayload,
    this.audioBytes,
  });

  final int messageType;
  final int eventId;
  final String? sessionId;
  final int? errorCode;
  final Map<String, Object?>? jsonPayload;
  final Uint8List? audioBytes;
}

/// Custom 4-byte-header binary framing protocol for Volcengine OpenSpeech V3
/// (`wss://openspeech.bytedance.com/api/v3/realtime/dialogue`).
abstract final class DoubaoBinaryProtocol {
  static const int protocolVersion = 0x1;
  static const int headerSizeUnits = 0x1; // 1 * 4 bytes

  // Message types (high 4 bits of byte 1)
  static const int clientFullRequest = 0x1;
  static const int clientAudioOnlyRequest = 0x2;
  static const int serverFullResponse = 0x9;
  static const int serverAck = 0xB;
  static const int serverErrorResponse = 0xF;

  // Message flags (low 4 bits of byte 1)
  static const int flagHasEvent = 0x4;
  static const int flagHasPositiveSequence = 0x1;
  static const int flagHasNegativeSequence = 0x2;
  static const int flagHasSequence = 0x3;

  // Serialization (high 4 bits of byte 2)
  static const int serializationNone = 0x0;
  static const int serializationJson = 0x1;

  // Compression (low 4 bits of byte 2)
  static const int compressionNone = 0x0;
  static const int compressionGzip = 0x1;

  // Client event IDs
  static const int evtStartConnection = 1;
  static const int evtFinishConnection = 2;
  static const int evtStartSession = 100;
  static const int evtFinishSession = 102;
  static const int evtAudioTask = 200;
  static const int evtChatTextQuery = 501;

  // Server event IDs
  static const int svrConnectionStarted = 50;
  static const int svrConnectionFailed = 51;
  static const int svrConnectionFinished = 52;
  static const int svrSessionStarted = 150;
  static const int svrSessionFinished = 152;
  static const int svrSessionFailed = 153;
  static const int svrUsageResponse = 154;
  static const int svrTtsSentenceStart = 350;
  static const int svrTtsSentenceEnd = 351;
  static const int svrTtsResponse = 352;
  static const int svrTtsEnded = 359;
  static const int svrAsrInfo = 450;
  static const int svrAsrResponse = 451;
  static const int svrAsrEnded = 459;
  static const int svrChatResponse = 550;
  static const int svrChatEnded = 559;
  static const int svrDialogError = 599;

  static Uint8List _buildHeader({
    required int messageType,
    required int messageFlags,
    required int serialization,
    required int compression,
  }) {
    return Uint8List.fromList(<int>[
      (protocolVersion << 4) | headerSizeUnits,
      (messageType << 4) | messageFlags,
      (serialization << 4) | compression,
      0x00,
    ]);
  }

  static Uint8List _uint32BE(int value) {
    final data = ByteData(4)..setUint32(0, value, Endian.big);
    return data.buffer.asUint8List();
  }

  static Uint8List encodeJsonEvent({
    required int eventId,
    Map<String, Object?> payload = const <String, Object?>{},
    String? sessionId,
    bool useGzip = true,
  }) {
    final rawJson = utf8.encode(jsonEncode(payload));
    final body = useGzip ? Uint8List.fromList(gzip.encode(rawJson)) : rawJson;

    final builder = BytesBuilder(copy: false)
      ..add(
        _buildHeader(
          messageType: clientFullRequest,
          messageFlags: flagHasEvent,
          serialization: serializationJson,
          compression: useGzip ? compressionGzip : compressionNone,
        ),
      )
      ..add(_uint32BE(eventId));

    if (sessionId != null && sessionId.isNotEmpty) {
      final sidBytes = utf8.encode(sessionId);
      builder
        ..add(_uint32BE(sidBytes.length))
        ..add(sidBytes);
    }

    builder
      ..add(_uint32BE(body.length))
      ..add(body);
    return builder.takeBytes();
  }

  static Uint8List encodeAudioTask({
    required String sessionId,
    required Uint8List pcm16Mono16k,
    bool useGzip = true,
  }) {
    final body = useGzip
        ? Uint8List.fromList(gzip.encode(pcm16Mono16k))
        : pcm16Mono16k;
    final sidBytes = utf8.encode(sessionId);

    final builder = BytesBuilder(copy: false)
      ..add(
        _buildHeader(
          messageType: clientAudioOnlyRequest,
          messageFlags: flagHasEvent,
          serialization: serializationNone,
          compression: useGzip ? compressionGzip : compressionNone,
        ),
      )
      ..add(_uint32BE(evtAudioTask))
      ..add(_uint32BE(sidBytes.length))
      ..add(sidBytes)
      ..add(_uint32BE(body.length))
      ..add(body);
    return builder.takeBytes();
  }

  static DoubaoDecodedFrame? decodeServerFrame(Uint8List raw) {
    if (raw.length < 4) return null;

    final headerSizeBytes = (raw[0] & 0x0F) * 4;
    if (raw.length < headerSizeBytes) return null;

    final messageType = (raw[1] >> 4) & 0x0F;
    final messageFlags = raw[1] & 0x0F;
    final serialization = (raw[2] >> 4) & 0x0F;
    final compression = raw[2] & 0x0F;

    final view = ByteData.sublistView(raw);
    var offset = headerSizeBytes;

    // Optional sequence number when flag bits 0/1 are set (without event flag)
    final hasEvent = (messageFlags & flagHasEvent) != 0;
    final hasSequence = (messageFlags & flagHasSequence) != 0;

    if (messageType == serverErrorResponse) {
      int? errorCode;
      if (offset + 4 <= raw.length) {
        errorCode = view.getUint32(offset, Endian.big);
        offset += 4;
      }
      final payload = _readLengthPrefixedPayload(raw, view, offset);
      final decompressed = _maybeDecompress(payload, compression);
      Map<String, Object?>? json;
      if (decompressed.isNotEmpty) {
        final text = utf8.decode(decompressed, allowMalformed: true);
        try {
          final parsed = jsonDecode(text);
          json = parsed is Map
              ? Map<String, Object?>.from(parsed)
              : <String, Object?>{'message': text};
        } catch (_) {
          json = <String, Object?>{'message': text};
        }
      }
      return DoubaoDecodedFrame(
        messageType: messageType,
        eventId: svrDialogError,
        errorCode: errorCode,
        jsonPayload: json,
      );
    }

    if (hasSequence && !hasEvent && offset + 4 <= raw.length) {
      offset += 4;
    }

    var eventId = 0;
    if (hasEvent && offset + 4 <= raw.length) {
      eventId = view.getUint32(offset, Endian.big);
      offset += 4;
    }

    String? sessionId;
    final isConnectionEvent =
        eventId == svrConnectionStarted ||
        eventId == svrConnectionFailed ||
        eventId == svrConnectionFinished;
    if (hasEvent && !isConnectionEvent && offset + 4 <= raw.length) {
      final sidLen = view.getUint32(offset, Endian.big);
      offset += 4;
      if (sidLen > 0 && offset + sidLen <= raw.length) {
        sessionId = utf8.decode(
          Uint8List.sublistView(raw, offset, offset + sidLen),
          allowMalformed: true,
        );
        offset += sidLen;
      }
    }

    final payloadBytes = _readLengthPrefixedPayload(raw, view, offset);
    final decompressed = _maybeDecompress(payloadBytes, compression);

    if (messageType == serverAck ||
        (eventId == svrTtsResponse && serialization == serializationNone)) {
      return DoubaoDecodedFrame(
        messageType: messageType,
        eventId: eventId,
        sessionId: sessionId,
        audioBytes: decompressed,
      );
    }

    Map<String, Object?>? jsonPayload;
    if (decompressed.isNotEmpty) {
      if (serialization == serializationJson) {
        final text = utf8.decode(decompressed, allowMalformed: true);
        try {
          final parsed = jsonDecode(text);
          if (parsed is Map) {
            jsonPayload = Map<String, Object?>.from(parsed);
          }
        } catch (_) {
          // Leave null if payload is malformed.
        }
      }
    }

    return DoubaoDecodedFrame(
      messageType: messageType,
      eventId: eventId,
      sessionId: sessionId,
      jsonPayload: jsonPayload,
      audioBytes: serialization == serializationNone && decompressed.isNotEmpty
          ? decompressed
          : null,
    );
  }

  static Uint8List _readLengthPrefixedPayload(
    Uint8List raw,
    ByteData view,
    int offset,
  ) {
    if (offset + 4 > raw.length) return Uint8List(0);
    final payloadLen = view.getUint32(offset, Endian.big);
    final start = offset + 4;
    if (payloadLen == 0 || start >= raw.length) return Uint8List(0);
    final end = (start + payloadLen).clamp(start, raw.length);
    return Uint8List.sublistView(raw, start, end);
  }

  static Uint8List _maybeDecompress(Uint8List bytes, int compression) {
    if (bytes.isEmpty || compression != compressionGzip) return bytes;
    try {
      return Uint8List.fromList(gzip.decode(bytes));
    } catch (_) {
      return bytes;
    }
  }
}
