import 'dart:math' as math;
import 'dart:typed_data';

/// Lightweight silence gate with speech hangover & optional keep-alive frames.
///
/// By default [keepAliveInterval] is `null`, meaning pure silence transmits
/// **zero** uplink PCM frames (0 audio input token billing on Gemini Live and
/// Doubao V3 `input_mod: keep_alive`). Callers that require explicit audio
/// keep-alive frames may pass a non-null [keepAliveInterval].
class AudioTrafficOptimizer {
  AudioTrafficOptimizer({
    this.speechThreshold = 0.035,
    this.hangover = const Duration(milliseconds: 1600),
    this.keepAliveInterval,
  });

  final double speechThreshold;
  final Duration hangover;
  final Duration? keepAliveInterval;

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

    final keepAlive = keepAliveInterval;
    if (keepAlive != null &&
        (_lastSentAt == null ||
            current.difference(_lastSentAt!) >= keepAlive)) {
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
    // Use peak windowed RMS (40ms windows) so short utterances inside a 1s chunk
    // are not diluted below speechThreshold by surrounding silence.
    const windowSamples = 640;
    if (sampleCount <= windowSamples) {
      return _computeWindowRms(view, 0, sampleCount);
    }
    var peak = 0.0;
    for (var start = 0; start < sampleCount; start += windowSamples) {
      final end = math.min(sampleCount, start + windowSamples);
      final rms = _computeWindowRms(view, start, end);
      if (rms > peak) peak = rms;
    }
    return peak;
  }

  static double _computeWindowRms(ByteData view, int start, int end) {
    final count = end - start;
    if (count <= 0) return 0.0;
    var sumSq = 0.0;
    for (var i = start; i < end; i++) {
      final sample = view.getInt16(i * 2, Endian.little) / 32768.0;
      sumSq += sample * sample;
    }
    return (math.sqrt(sumSq / count) * 3.2).clamp(0.0, 1.0);
  }

  void reset() {
    _lastSpeechAt = null;
    _lastSentAt = null;
    _sentChunks = 0;
    _skippedChunks = 0;
  }
}
