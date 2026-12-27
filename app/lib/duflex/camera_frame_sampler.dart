import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

enum RawCameraPixelFormat { bgra8888, yuv420 }

/// DuFlex dual-tier camera frame sampler with static-scene deduplication:
/// - Idle/regular visual tracking: <= 1fps compressed JPEG (short edge 512px)
/// - Scene deduplication: skips near-identical frames (16x16 grayscale MAD < 6.0)
///   with an 8s keep-alive guarantee to slash realtime vision token spend.
/// - Speech-triggered or user-tapped focus frame: immediate 720px crisp JPEG.
/// - Zero-shutter raw frame compression (`compressRawFrame`) consumes live image
///   stream buffers directly in memory without ever triggering camera shutter audio.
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

  /// Directly subsamples & encodes live camera preview planes (BGRA8888 on iOS,
  /// YUV420 on Android) into a JPEG base64 payload with zero shutter audio.
  String? compressRawFrame({
    required int width,
    required int height,
    required RawCameraPixelFormat format,
    required Uint8List plane0Bytes,
    required int plane0BytesPerRow,
    Uint8List? uBytes,
    Uint8List? vBytes,
    int? uvRowStride,
    int? uvPixelStride,
    int sensorOrientation = 0,
    bool isFrontCamera = false,
    DateTime? now,
    bool forceHighDetail = false,
  }) {
    final current = now ?? DateTime.now();
    final highDetail = forceHighDetail || _pendingHighDetail;
    if (!highDetail && !shouldSampleNow(current)) {
      return null;
    }
    if (width <= 0 || height <= 0 || plane0Bytes.isEmpty) {
      return null;
    }

    final targetShortEdge = highDetail ? highDetailShortEdge : regularShortEdge;
    final minSide = width < height ? width : height;
    final scale = minSide > targetShortEdge ? targetShortEdge / minSide : 1.0;
    final outW = (width * scale).round().clamp(1, width);
    final outH = (height * scale).round().clamp(1, height);

    final sampled = img.Image(width: outW, height: outH);
    if (format == RawCameraPixelFormat.bgra8888) {
      for (var y = 0; y < outH; y++) {
        final srcY = ((y * height) ~/ outH).clamp(0, height - 1);
        final rowOffset = srcY * plane0BytesPerRow;
        for (var x = 0; x < outW; x++) {
          final srcX = ((x * width) ~/ outW).clamp(0, width - 1);
          final idx = rowOffset + srcX * 4;
          if (idx + 2 >= plane0Bytes.length) continue;
          final b = plane0Bytes[idx];
          final g = plane0Bytes[idx + 1];
          final r = plane0Bytes[idx + 2];
          sampled.setPixelRgb(x, y, r, g, b);
        }
      }
    } else {
      final hasUv =
          uBytes != null &&
          vBytes != null &&
          uvRowStride != null &&
          uvPixelStride != null &&
          uvPixelStride > 0;
      for (var y = 0; y < outH; y++) {
        final srcY = ((y * height) ~/ outH).clamp(0, height - 1);
        final yRowOffset = srcY * plane0BytesPerRow;
        final uvY = srcY >> 1;
        for (var x = 0; x < outW; x++) {
          final srcX = ((x * width) ~/ outW).clamp(0, width - 1);
          final yIdx = yRowOffset + srcX;
          if (yIdx >= plane0Bytes.length) continue;
          final yVal = plane0Bytes[yIdx];
          if (!hasUv) {
            sampled.setPixelRgb(x, y, yVal, yVal, yVal);
            continue;
          }
          final uvIdx = uvY * uvRowStride + (srcX >> 1) * uvPixelStride;
          if (uvIdx >= uBytes.length || uvIdx >= vBytes.length) {
            sampled.setPixelRgb(x, y, yVal, yVal, yVal);
            continue;
          }
          final u = uBytes[uvIdx] - 128;
          final v = vBytes[uvIdx] - 128;
          final r = (yVal + ((359 * v) >> 8)).clamp(0, 255);
          final g = (yVal - ((88 * u + 183 * v) >> 8)).clamp(0, 255);
          final b = (yVal + ((454 * u) >> 8)).clamp(0, 255);
          sampled.setPixelRgb(x, y, r, g, b);
        }
      }
    }

    var oriented = sampled;
    final normalizedAngle = ((sensorOrientation % 360) + 360) % 360;
    if (normalizedAngle == 90 ||
        normalizedAngle == 180 ||
        normalizedAngle == 270) {
      oriented = img.copyRotate(sampled, angle: normalizedAngle);
    }
    if (isFrontCamera) {
      oriented = img.flipHorizontal(oriented);
    }

    final signature = _computeSignature(oriented);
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

    final jpeg = img.encodeJpg(
      oriented,
      quality: highDetail ? 82 : jpegQuality,
    );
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
