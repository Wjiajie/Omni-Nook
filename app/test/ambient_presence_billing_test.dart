import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_nook/core/cache/audio_traffic_optimizer.dart';
import 'package:omni_nook/duflex/pcm_preroll_ring_buffer.dart';
import 'package:omni_nook/duflex/voice_presence_detector.dart';

Uint8List _generateSinePcm16({
  required double freqHz,
  required double amplitude,
  int durationMs = 200,
  int sampleRate = 16000,
}) {
  final sampleCount = (sampleRate * durationMs) ~/ 1000;
  final bytes = Uint8List(sampleCount * 2);
  final view = ByteData.sublistView(bytes);
  for (var i = 0; i < sampleCount; i++) {
    final sample =
        math.sin(2 * math.pi * freqHz * i / sampleRate) * amplitude * 32767.0;
    view.setInt16(i * 2, sample.round().clamp(-32768, 32767), Endian.little);
  }
  return bytes;
}

Uint8List _generateHighFreqHissPcm16({
  int durationMs = 200,
  int sampleRate = 16000,
}) {
  // Alternating signs -> ZCR near 1.0 (far above human speech band <= 0.34).
  final sampleCount = (sampleRate * durationMs) ~/ 1000;
  final bytes = Uint8List(sampleCount * 2);
  final view = ByteData.sublistView(bytes);
  for (var i = 0; i < sampleCount; i++) {
    view.setInt16(i * 2, i.isEven ? 6000 : -6000, Endian.little);
  }
  return bytes;
}

void main() {
  group('PcmPrerollRingBuffer zero-clip first syllable guarantee', () {
    test(
      'retains chronologically ordered trailing 500ms and clears on drain',
      () {
        // 16kHz * 2B * 500ms = 16,000 bytes capacity
        final ring = PcmPrerollRingBuffer(
          sampleRate: 16000,
          maxDurationMs: 500,
        );
        expect(ring.capacityBytes, 16000);

        final chunkA = Uint8List.fromList(List<int>.filled(10000, 1));
        final chunkB = Uint8List.fromList(List<int>.filled(10000, 2));
        ring
          ..append(chunkA)
          ..append(chunkB);

        expect(ring.length, 16000);
        final drained = ring.drain();
        expect(drained.length, 16000);
        // First 6000 bytes are tail of chunkA (1), last 10000 bytes are chunkB (2)
        expect(drained.sublist(0, 6000).every((int b) => b == 1), isTrue);
        expect(drained.sublist(6000).every((int b) => b == 2), isTrue);
        expect(ring.isEmpty, isTrue);
      },
    );
  });

  group('VoicePresenceDetector & UserCadenceAnalyzer', () {
    test(
      'rejects silence and high-ZCR hiss/click noise, confirms human speech',
      () {
        final detector = VoicePresenceDetector(onsetFramesRequired: 2);
        final silence = Uint8List(6400);
        final hiss = _generateHighFreqHissPcm16();
        final humanVoice = _generateSinePcm16(freqHz: 420, amplitude: 0.25);

        final silentRes = detector.analyzePcm16(silence);
        expect(silentRes.isHumanSpeech, isFalse);
        expect(silentRes.speechOnsetConfirmed, isFalse);

        final hissRes = detector.analyzePcm16(hiss);
        expect(hissRes.isHumanSpeech, isFalse);
        expect(hissRes.speechOnsetConfirmed, isFalse);

        // Single frame does not prematurely confirm onset (filters 1-frame knocks)
        final firstVoice = detector.analyzePcm16(humanVoice);
        expect(firstVoice.isHumanSpeech, isTrue);
        expect(firstVoice.speechOnsetConfirmed, isFalse);

        // Second consecutive speech frame confirms real speech onset
        final secondVoice = detector.analyzePcm16(humanVoice);
        expect(secondVoice.speechOnsetConfirmed, isTrue);
      },
    );

    test('adapts auto-end delay to speaker cadence and clamps continuous-clock providers', () {
      final detector = VoicePresenceDetector(onsetFramesRequired: 1);
      final voice = _generateSinePcm16(freqHz: 380, amplitude: 0.28);
      final silence = Uint8List(6400);
      final t0 = DateTime(2026, 12, 28, 22, 0, 0);

      // Utterance 1 -> 2.4s thoughtful pause -> Utterance 2
      detector.analyzePcm16(voice, now: t0);
      detector.analyzePcm16(
        silence,
        now: t0.add(const Duration(milliseconds: 900)),
      );
      detector.analyzePcm16(
        voice,
        now: t0.add(const Duration(milliseconds: 2600)),
      );

      final tokenBilled = detector.computeCadenceSnapshot(
        requiresContinuousAudioClock: false,
      );
      final continuousClock = detector.computeCadenceSnapshot(
        requiresContinuousAudioClock: true,
      );

      expect(tokenBilled.observedUtterances, 2);
      expect(tokenBilled.avgPauseMs, greaterThan(1800));
      expect(
        tokenBilled.recommendedAutoEndDelay.inSeconds,
        greaterThanOrEqualTo(8),
      );
      // MiniCPM-o 5.5 continuous clock is tightly clamped to <= 6.5s
      expect(
        continuousClock.recommendedAutoEndDelay.inMilliseconds,
        lessThanOrEqualTo(6500),
      );
    });
  });

  group('AudioTrafficOptimizer zero-silence-billing default', () {
    test('transmits zero PCM chunks during prolonged silence when keepAliveInterval is null', () {
      final gate = AudioTrafficOptimizer();
      final silence = Uint8List(6400);
      final t0 = DateTime(2026, 12, 28, 22, 0, 0);

      for (var i = 0; i < 60; i++) {
        final forwarded = gate.shouldForwardChunk(
          enabled: true,
          pcm16Mono: silence,
          precomputedRms: 0.0,
          now: t0.add(Duration(seconds: i)),
        );
        expect(forwarded, isFalse);
      }
      expect(gate.sentChunks, 0);
      expect(gate.skippedChunks, 60);
      expect(gate.savingsRatio, 1.0);
    });
  });
}
