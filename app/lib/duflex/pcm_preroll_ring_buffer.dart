import 'dart:typed_data';

/// Fixed-capacity circular PCM16 ring buffer retaining the most recent [maxDurationMs]
/// (default 500ms @ 16kHz mono = 16,000 bytes) of local microphone audio in RAM
/// at zero network/cloud cost.
///
/// When on-device VAD detects human speech onset, [drain] flushes the pre-roll
/// frames immediately ahead of the live speech stream so the user's very first
/// syllable is never clipped during WebSocket handshake.
class PcmPrerollRingBuffer {
  PcmPrerollRingBuffer({int sampleRate = 16000, int maxDurationMs = 500})
    : capacityBytes = ((sampleRate * 2 * maxDurationMs) ~/ 1000).clamp(
        640,
        160000,
      ),
      _buffer = Uint8List(
        ((sampleRate * 2 * maxDurationMs) ~/ 1000).clamp(640, 160000),
      );

  final int capacityBytes;
  final Uint8List _buffer;

  int _writePos = 0;
  int _length = 0;

  int get length => _length;
  bool get isEmpty => _length == 0;

  void append(Uint8List pcmBytes) {
    if (pcmBytes.isEmpty) return;
    if (pcmBytes.length >= capacityBytes) {
      final start = pcmBytes.length - capacityBytes;
      _buffer.setRange(0, capacityBytes, pcmBytes, start);
      _writePos = 0;
      _length = capacityBytes;
      return;
    }

    final firstPart = capacityBytes - _writePos;
    if (pcmBytes.length <= firstPart) {
      _buffer.setRange(_writePos, _writePos + pcmBytes.length, pcmBytes, 0);
      _writePos = (_writePos + pcmBytes.length) % capacityBytes;
    } else {
      _buffer.setRange(_writePos, capacityBytes, pcmBytes, 0);
      final remaining = pcmBytes.length - firstPart;
      _buffer.setRange(0, remaining, pcmBytes, firstPart);
      _writePos = remaining;
    }
    _length = (_length + pcmBytes.length).clamp(0, capacityBytes);
  }

  /// Returns buffered PCM in chronological order and clears the ring.
  Uint8List drain() {
    if (_length == 0) return Uint8List(0);
    final out = Uint8List(_length);
    if (_length < capacityBytes) {
      final start = (_writePos - _length + capacityBytes) % capacityBytes;
      final firstLen = (capacityBytes - start).clamp(0, _length);
      out.setRange(0, firstLen, _buffer, start);
      if (firstLen < _length) {
        out.setRange(firstLen, _length, _buffer, 0);
      }
    } else {
      final tailLen = capacityBytes - _writePos;
      out.setRange(0, tailLen, _buffer, _writePos);
      if (_writePos > 0) {
        out.setRange(tailLen, capacityBytes, _buffer, 0);
      }
    }
    clear();
    return out;
  }

  void clear() {
    _writePos = 0;
    _length = 0;
  }
}
