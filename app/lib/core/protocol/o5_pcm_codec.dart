import 'dart:convert';
import 'dart:typed_data';

/// PCM16 (s16le) <-> float32 LE audio conversion utilities matching
/// `OpenBMB/CPM-o-Desktop` (`packages/core/src/plugins/o5-adapter/pcm.ts`).
///
/// MiniCPM-o 5.5 (`semantic-v5`) wire contract:
/// - Uplink: 16 kHz mono float32 LE base64, exact 1.0s unit (`64,000` bytes).
/// - Downlink: 24 kHz mono float32 LE base64 -> converted to PCM16 s16le for playback.
abstract final class O5PcmCodec {
  static const int _pcm16Max = 32767;
  static const int _pcm16Min = -32768;
  static const double _pcm16Scale = 32768.0;

  /// Normalizes PCM16 mono bytes to an exact 1.0-second unit (`sampleRate * 2` bytes).
  /// Zero-pads shorter buffers (including empty silence-gated chunks) and slices longer ones.
  static Uint8List normalizeOneSecondPcm16(
    Uint8List pcm16, {
    int sampleRate = 16000,
  }) {
    final targetBytes = sampleRate * 2;
    if (pcm16.length == targetBytes) {
      return pcm16;
    }
    final normalized = Uint8List(targetBytes);
    final usableLength = pcm16.length.isOdd ? pcm16.length - 1 : pcm16.length;
    final copyLength = usableLength > targetBytes ? targetBytes : usableLength;
    if (copyLength > 0) {
      normalized.setRange(0, copyLength, pcm16);
    }
    return normalized;
  }

  /// Converts PCM16 s16le bytes into float32 LE bytes (`sample / 32768.0`).
  static Uint8List pcm16ToFloat32Le(Uint8List pcm16) {
    if (pcm16.length.isOdd) {
      throw ArgumentError('Invalid PCM16 byte length: ${pcm16.length}');
    }
    final inData = ByteData.sublistView(pcm16);
    final out = Uint8List(pcm16.length * 2);
    final outData = ByteData.sublistView(out);
    for (var i = 0; i < pcm16.length; i += 2) {
      final sample = inData.getInt16(i, Endian.little);
      outData.setFloat32(i * 2, sample / _pcm16Scale, Endian.little);
    }
    return out;
  }

  /// Converts float32 LE bytes into PCM16 s16le bytes with clamping and NaN/Inf safety.
  static Uint8List float32LeToPcm16(Uint8List raw) {
    final usableBytes = raw.length - (raw.length % 4);
    if (usableBytes <= 0) {
      return Uint8List(0);
    }
    final inData = ByteData.sublistView(raw, 0, usableBytes);
    final out = Uint8List(usableBytes ~/ 2);
    final outData = ByteData.sublistView(out);
    for (var i = 0; i < usableBytes; i += 4) {
      var value = inData.getFloat32(i, Endian.little);
      if (value.isNaN || !value.isFinite) {
        value = 0.0;
      }
      final int sample;
      if (value >= 1.0) {
        sample = _pcm16Max;
      } else if (value <= -1.0) {
        sample = _pcm16Min;
      } else {
        sample = (value * _pcm16Scale).round();
      }
      outData.setInt16(i ~/ 2, sample, Endian.little);
    }
    return out;
  }

  /// Encodes PCM16 s16le bytes into base64(float32 LE) for `input.append.input.audio_base64`.
  static String pcm16ToFloat32Base64(Uint8List pcm16) {
    return base64Encode(pcm16ToFloat32Le(pcm16));
  }

  /// Decodes base64(float32 LE) from server audio deltas into PCM16 s16le for hardware playback.
  static Uint8List float32Base64ToPcm16(String encoded) {
    return float32LeToPcm16(base64Decode(encoded));
  }
}
