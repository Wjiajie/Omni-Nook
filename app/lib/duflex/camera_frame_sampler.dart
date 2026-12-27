import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// DuFlex dual-tier camera frame sampler with static-scene deduplication:
/// - Idle/regular visual tracking: <= 1fps compressed JPEG (short edge 512px)
/// - Scene deduplication: skips near-identical frames (16x16 grayscale MAD < 6.0)
///   with an 8s keep-alive guarantee to slash realtime vision token spend.
/// - Speech-triggered or user-tapped focus frame: immediate 720px crisp JPEG.
class CameraFrameSampler {
  CameraFrameSampler({
    this.regularInterval = const Duration(seconds: 1),
    this.maxStaticSkipInterval = const Duration(seconds: 8),
    this.sceneChangeThreshold = 6.0,
    this.regularShortEdge = 512,
    this.highDetailShortEdge = 720,
    this.jpegQuality = 72,
  });

  final Duration regularInterval;
  final Duration maxStaticSkipInterval;
  final double sceneChangeThreshold;
  final int regularShortEdge;
  final int highDetailShortEdge;
  final int jpegQuality;

  DateTime? _lastSampledAt;
  DateTime? _lastEmittedAt;
  Uint8List? _lastSignature;
  bool _pendingHighDetail = false;
  String? _latestEncodedFrame;

  String? get latestEncodedFrame => _latestEncodedFrame;

  void requestHighDetailFrame() {
    _pendingHighDetail = true;
  }

  bool shouldSampleNow([DateTime? now]) {
    final current = now ?? DateTime.now();
    if (_pendingHighDetail) {
      return true;
    }
    if (_lastSampledAt == null) {
      return true;
    }
    return current.difference(_lastSampledAt!) >= regularInterval;
  }

  /// Compresses raw image bytes to target short-edge JPEG base64 and skips
  /// redundant unchanged frames unless [forceHighDetail] or keep-alive fires.
  String? compressAndTrack(
    Uint8List rawBytes, {
    DateTime? now,
    bool forceHighDetail = false,
  }) {
    final current = now ?? DateTime.now();
    final highDetail = forceHighDetail || _pendingHighDetail;
    if (!highDetail && !shouldSampleNow(current)) {
      return null;
    }

    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return null;
    }

    final signature = _computeSignature(decoded);
    _lastSampledAt = current;

    if (!highDetail &&
        _lastSignature != null &&
        _lastEmittedAt != null &&
        current.difference(_lastEmittedAt!) < maxStaticSkipInterval) {
      final diff = _meanAbsoluteDiff(_lastSignature!, signature);
      if (diff < sceneChangeThreshold) {
        return null;
      }
    }

    final targetEdge = highDetail ? highDetailShortEdge : regularShortEdge;
    final resized = _resizeByShortEdge(decoded, targetEdge);
    final jpeg = img.encodeJpg(resized, quality: highDetail ? 82 : jpegQuality);
    _pendingHighDetail = false;
    _lastSignature = signature;
    _lastEmittedAt = current;
    _latestEncodedFrame = base64Encode(jpeg);
    return _latestEncodedFrame;
  }

  Uint8List _computeSignature(img.Image source) {
    const dim = 16;
    final thumb = img.copyResize(source, width: dim, height: dim);
    final luma = Uint8List(dim * dim);
    var idx = 0;
    for (var y = 0; y < dim; y++) {
      for (var x = 0; x < dim; x++) {
        final px = thumb.getPixel(x, y);
        luma[idx++] = ((px.r * 299 + px.g * 587 + px.b * 114) ~/ 1000).clamp(
          0,
          255,
        );
      }
    }
    return luma;
  }

  double _meanAbsoluteDiff(Uint8List a, Uint8List b) {
    if (a.length != b.length || a.isEmpty) return 255.0;
    var total = 0;
    for (var i = 0; i < a.length; i++) {
      total += (a[i] - b[i]).abs();
    }
    return total / a.length;
  }

  String? consumeLatestFrame() {
    final frame = _latestEncodedFrame;
    _latestEncodedFrame = null;
    return frame;
  }

  void reset() {
    _lastSampledAt = null;
    _lastEmittedAt = null;
    _lastSignature = null;
    _pendingHighDetail = false;
    _latestEncodedFrame = null;
  }

  img.Image _resizeByShortEdge(img.Image source, int shortEdge) {
    final minSide = source.width < source.height ? source.width : source.height;
    if (minSide <= shortEdge) {
      return source;
    }
    final scale = shortEdge / minSide;
    return img.copyResize(
      source,
      width: (source.width * scale).round(),
      height: (source.height * scale).round(),
      interpolation: img.Interpolation.linear,
    );
  }
}
