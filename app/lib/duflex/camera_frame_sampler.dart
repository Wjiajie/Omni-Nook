import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// DuFlex dual-tier camera frame sampler (`docs/04-duflex-reference-guide.md` §3.1):
/// - Idle/regular visual tracking: <= 1fps compressed JPEG (short edge 512px)
/// - Speech-triggered or user-tapped focus frame: immediate 720px crisp JPEG
class CameraFrameSampler {
  CameraFrameSampler({
    this.regularInterval = const Duration(seconds: 1),
    this.regularShortEdge = 512,
    this.highDetailShortEdge = 720,
    this.jpegQuality = 72,
  });

  final Duration regularInterval;
  final int regularShortEdge;
  final int highDetailShortEdge;
  final int jpegQuality;

  DateTime? _lastSampledAt;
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

  /// Compresses raw image bytes (JPEG/PNG captured from camera) to target short-edge
  /// JPEG base64 according to DuFlex bandwidth rules.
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

    final targetEdge = highDetail ? highDetailShortEdge : regularShortEdge;
    final resized = _resizeByShortEdge(decoded, targetEdge);
    final jpeg = img.encodeJpg(resized, quality: highDetail ? 82 : jpegQuality);
    _lastSampledAt = current;
    _pendingHighDetail = false;
    _latestEncodedFrame = base64Encode(jpeg);
    return _latestEncodedFrame;
  }

  String? consumeLatestFrame() {
    final frame = _latestEncodedFrame;
    _latestEncodedFrame = null;
    return frame;
  }

  void reset() {
    _lastSampledAt = null;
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
