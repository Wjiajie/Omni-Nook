import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Frame-level result from [VoicePresenceDetector].
@immutable
class VadFrameAssessment {
  const VadFrameAssessment({
    required this.isHumanSpeech,
    required this.speechOnsetConfirmed,
    required this.rms,
    required this.zeroCrossingRate,
    required this.consecutiveSpeechFrames,
  });

  final bool isHumanSpeech;
  final bool speechOnsetConfirmed;
  final double rms;
  final double zeroCrossingRate;
  final int consecutiveSpeechFrames;
}

/// Adaptive user cadence metrics captured during a smart-presence session
/// so Omni-Nook estimates when the user's current utterance/turn has genuinely
/// finished before auto-disconnecting cloud audio to save billing.
@immutable
class UserCadenceSnapshot {
  const UserCadenceSnapshot({
    required this.observedUtterances,
    required this.avgPauseMs,
    required this.recommendedAutoEndDelay,
    required this.pauseBudgetMs,
  });

  final int observedUtterances;
  final int avgPauseMs;
  final Duration recommendedAutoEndDelay;
  final int pauseBudgetMs;
}

/// On-device dual-feature Voice Activity Detector + User Cadence Analyzer.
///
/// Compared to raw RMS thresholds, combining windowed RMS energy with human
/// voice Zero-Crossing Rate (`0.015..0.32`) and multi-frame onset confirmation
/// rejects impulsive desk taps, keyboard clicks, and steady fan hum so cloud
/// sessions are only woken by real human speech.
class VoicePresenceDetector {
  VoicePresenceDetector({
    this.minSpeechRms = 0.042,
    this.minZcr = 0.012,
    this.maxZcr = 0.34,
    this.onsetFramesRequired = 2,
  });

  final double minSpeechRms;
  final double minZcr;
  final double maxZcr;
  final int onsetFramesRequired;

  int _consecutiveSpeechFrames = 0;
  bool _inUtterance = false;
  DateTime? _lastSpeechAt;
  DateTime? _utteranceEndedAt;
  int _observedUtterances = 0;
  final List<int> _interClausePauseSamplesMs = <int>[];

  int get observedUtterances => _observedUtterances;

  /// Evaluates a 16kHz PCM16 mono frame locally (0 network cost).
  VadFrameAssessment analyzePcm16(Uint8List pcm16Mono, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    if (pcm16Mono.length < 4) {
      _consecutiveSpeechFrames = 0;
      return const VadFrameAssessment(
        isHumanSpeech: false,
        speechOnsetConfirmed: false,
        rms: 0.0,
        zeroCrossingRate: 0.0,
        consecutiveSpeechFrames: 0,
      );
    }

    final stats = _extractSpeechFeatures(pcm16Mono);
    final isVoiceLike =
        stats.rms >= minSpeechRms && stats.zcr >= minZcr && stats.zcr <= maxZcr;

    if (isVoiceLike) {
      _consecutiveSpeechFrames += 1;
      if (!_inUtterance && _consecutiveSpeechFrames >= onsetFramesRequired) {
        if (_utteranceEndedAt != null) {
          final gapMs = ts.difference(_utteranceEndedAt!).inMilliseconds;
          if (gapMs >= 250 && gapMs <= 6000) {
            _interClausePauseSamplesMs.add(gapMs);
            if (_interClausePauseSamplesMs.length > 12) {
              _interClausePauseSamplesMs.removeAt(0);
            }
          }
        }
        _inUtterance = true;
        _observedUtterances += 1;
      }
      _lastSpeechAt = ts;
    } else {
      if (_inUtterance &&
          _lastSpeechAt != null &&
          ts.difference(_lastSpeechAt!).inMilliseconds >= 650) {
        _inUtterance = false;
        _utteranceEndedAt = _lastSpeechAt;
      }
      _consecutiveSpeechFrames = 0;
    }

    return VadFrameAssessment(
      isHumanSpeech: isVoiceLike,
      speechOnsetConfirmed: _consecutiveSpeechFrames >= onsetFramesRequired,
      rms: stats.rms,
      zeroCrossingRate: stats.zcr,
      consecutiveSpeechFrames: _consecutiveSpeechFrames,
    );
  }

  /// Computes an adaptive auto-disconnect grace window based on the user's
  /// observed pause cadence and the active provider's billing clock model.
  ///
  /// - Thoughtful speakers who pause longer between sentences receive a more
  ///   patient window before auto-disconnect (up to 11s on token-billed engines);
  /// - Crisp/fast speakers disconnect sooner (5.5s..7.5s) to minimize idle cost;
  /// - Continuous-clock providers (MiniCPM-o 5.5) enforce a tight 6.5s cap.
  UserCadenceSnapshot computeCadenceSnapshot({
    required bool requiresContinuousAudioClock,
  }) {
    final avgPauseMs = _interClausePauseSamplesMs.isEmpty
        ? 1100
        : (_interClausePauseSamplesMs.reduce((a, b) => a + b) ~/
              _interClausePauseSamplesMs.length);

    // Pause budget prevents cutting off reflective speakers mid-thought.
    final pauseBudgetMs = (avgPauseMs * 1.35).round().clamp(950, 2200);

    // Post-AI-reply auto-disconnect delay adapts to speaker rhythm.
    final rawAutoEndMs = 4500 + (avgPauseMs * 2.2).round();
    final clampedAutoEndMs = requiresContinuousAudioClock
        ? rawAutoEndMs.clamp(4500, 6500)
        : rawAutoEndMs.clamp(5500, 11000);

    return UserCadenceSnapshot(
      observedUtterances: _observedUtterances,
      avgPauseMs: avgPauseMs,
      recommendedAutoEndDelay: Duration(milliseconds: clampedAutoEndMs),
      pauseBudgetMs: pauseBudgetMs,
    );
  }

  void resetSession() {
    _consecutiveSpeechFrames = 0;
    _inUtterance = false;
    _lastSpeechAt = null;
    _utteranceEndedAt = null;
  }

  ({double rms, double zcr}) _extractSpeechFeatures(Uint8List pcm16Bytes) {
    final sampleCount = pcm16Bytes.length ~/ 2;
    if (sampleCount <= 1) return (rms: 0.0, zcr: 0.0);
    final view = ByteData.sublistView(pcm16Bytes);

    // Evaluate 40ms sub-windows (640 samples @ 16kHz) and pick the strongest
    // voice-like window so brief words inside a chunk are never diluted.
    const windowSamples = 640;
    var bestRms = 0.0;
    var bestZcr = 0.0;

    for (var start = 0; start < sampleCount; start += windowSamples) {
      final end = math.min(sampleCount, start + windowSamples);
      final count = end - start;
      if (count <= 1) continue;

      var sumSq = 0.0;
      var crossings = 0;
      var prev = view.getInt16(start * 2, Endian.little);
      sumSq += (prev / 32768.0) * (prev / 32768.0);
      for (var i = start + 1; i < end; i++) {
        final cur = view.getInt16(i * 2, Endian.little);
        final norm = cur / 32768.0;
        sumSq += norm * norm;
        if ((prev >= 0 && cur < 0) || (prev < 0 && cur >= 0)) {
          crossings += 1;
        }
        prev = cur;
      }
      final rms = (math.sqrt(sumSq / count) * 3.2).clamp(0.0, 1.0);
      final zcr = crossings / (count - 1);
      if (rms > bestRms) {
        bestRms = rms;
        bestZcr = zcr;
      }
    }
    return (rms: bestRms, zcr: bestZcr);
  }
}
