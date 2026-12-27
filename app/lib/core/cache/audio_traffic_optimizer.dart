import 'dart:math' as math;
import 'dart:typed_data';

/// Lightweight silence gate with speech hangover & periodic keep-alive frames.
/// Reduces unnecessary realtime audio token billing when the user is quiet while
/// preserving natural end-of-speech context for server VAD.
class AudioTrafficOptimizer {
  AudioTrafficOptimizer({
    this.speechThreshold = 0.035,
    this.hangover = const Duration(milliseconds: 1600),
    this.keepAliveInterval = const Duration(seconds: 4),
  });

  final double speechThreshold;
  final Duration hangover;
  final Duration keepAliveInterval;

  DateTime? _lastSpeechAt;
  DateTime? _lastSentAt;
  int _sentChunks = 0;
  int _skippedChunks = 0;

  int get sentChunks => _sentChunks;
  int get skippedChunks => _skippedChunks;
  double get savingsRatio {
    final total = _sentChunks + _skippedChunks;
    return total > 0 ? _skippedChunks / total : 0.0;
  }

  bool shouldForwardChunk({
    required bool enabled,
    required Uint8List pcm16Mono,
    double? precomputedRms,
    DateTime? now,
  }) {
    if (!enabled) {
      _sentChunks += 1;
      _lastSentAt = now ?? DateTime.now();
      return true;
    }

    final current = now ?? DateTime.now();
    final rms = precomputedRms ?? computePcm16Rms(pcm16Mono);

    if (rms >= speechThreshold) {
      _lastSpeechAt = current;
      _lastSentAt = current;
      _sentChunks += 1;
      return true;
    }

    if (_lastSpeechAt != null &&
        current.difference(_lastSpeechAt!) <= hangover) {
      _lastSentAt = current;
      _sentChunks += 1;
      return true;
    }

    if (_lastSentAt == null ||
        current.difference(_lastSentAt!) >= keepAliveInterval) {
      _lastSentAt = current;
      _sentChunks += 1;
      return true;
    }

    _skippedChunks += 1;
    return false;
  }

  static double computePcm16Rms(Uint8List pcm16Bytes) {
    if (pcm16Bytes.length < 2) return 0.0;
    final sampleCount = pcm16Bytes.length ~/ 2;
    final view = ByteData.sublistView(pcm16Bytes);
    var sumSq = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final sample = view.getInt16(i * 2, Endian.little) / 32768.0;
      sumSq += sample * sample;
    }
    return (math.sqrt(sumSq / sampleCount) * 3.2).clamp(0.0, 1.0);
  }

  void reset() {
    _lastSpeechAt = null;
    _lastSentAt = null;
    _sentChunks = 0;
    _skippedChunks = 0;
  }
}
