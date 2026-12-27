import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:omni_nook/duflex/camera_frame_sampler.dart';

Uint8List _makeBgraFrame({
  required int width,
  required int height,
  required int b,
  required int g,
  required int r,
}) {
  final bytes = Uint8List(width * height * 4);
  for (var i = 0; i < width * height; i++) {
    final o = i * 4;
    bytes[o] = b;
    bytes[o + 1] = g;
    bytes[o + 2] = r;
    bytes[o + 3] = 255;
  }
  return bytes;
}

void main() {
  group('CameraFrameSampler zero-shutter raw stream compression', () {
    test('compresses BGRA8888, throttles at 1fps, dedups static frames, and honors high detail', () {
      final sampler = CameraFrameSampler(
        regularInterval: const Duration(seconds: 1),
        maxStaticSkipInterval: const Duration(seconds: 8),
        sceneChangeThreshold: 6.0,
      );
      final t0 = DateTime(2026, 12, 27, 17, 0, 0);

      final red = _makeBgraFrame(width: 64, height: 48, b: 10, g: 20, r: 220);
      final first = sampler.compressRawFrame(
        width: 64,
        height: 48,
        format: RawCameraPixelFormat.bgra8888,
        plane0Bytes: red,
        plane0BytesPerRow: 64 * 4,
        now: t0,
      );
      expect(first, isNotNull);
      final decodedFirst = img.decodeJpg(base64Decode(first!));
      expect(decodedFirst, isNotNull);
      expect(decodedFirst!.width, 64);
      expect(decodedFirst.height, 48);

      // Too soon -> throttled
      expect(
        sampler.compressRawFrame(
          width: 64,
          height: 48,
          format: RawCameraPixelFormat.bgra8888,
          plane0Bytes: red,
          plane0BytesPerRow: 64 * 4,
          now: t0.add(const Duration(milliseconds: 400)),
        ),
        isNull,
      );

      // Identical scene after 1s -> deduplicated
      expect(
        sampler.compressRawFrame(
          width: 64,
          height: 48,
          format: RawCameraPixelFormat.bgra8888,
          plane0Bytes: red,
          plane0BytesPerRow: 64 * 4,
          now: t0.add(const Duration(seconds: 2)),
        ),
        isNull,
      );

      // Distinct scene after 2s -> emitted
      final blue = _makeBgraFrame(width: 64, height: 48, b: 230, g: 60, r: 15);
      final changed = sampler.compressRawFrame(
        width: 64,
        height: 48,
        format: RawCameraPixelFormat.bgra8888,
        plane0Bytes: blue,
        plane0BytesPerRow: 64 * 4,
        now: t0.add(const Duration(seconds: 3)),
      );
      expect(changed, isNotNull);

      // High-detail request bypasses throttle and deduplication immediately
      sampler.requestHighDetailFrame();
      final hi = sampler.compressRawFrame(
        width: 64,
        height: 48,
        format: RawCameraPixelFormat.bgra8888,
        plane0Bytes: blue,
        plane0BytesPerRow: 64 * 4,
        now: t0.add(const Duration(seconds: 3, milliseconds: 100)),
      );
      expect(hi, isNotNull);
    });

    test('compresses Android YUV420 planes cleanly into valid JPEG', () {
      final sampler = CameraFrameSampler();
      const w = 64;
      const h = 48;
      final yPlane = Uint8List(w * h)..fillRange(0, w * h, 180);
      final uPlane = Uint8List((w ~/ 2) * (h ~/ 2))
        ..fillRange(0, (w ~/ 2) * (h ~/ 2), 90);
      final vPlane = Uint8List((w ~/ 2) * (h ~/ 2))
        ..fillRange(0, (w ~/ 2) * (h ~/ 2), 190);

      final encoded = sampler.compressRawFrame(
        width: w,
        height: h,
        format: RawCameraPixelFormat.yuv420,
        plane0Bytes: yPlane,
        plane0BytesPerRow: w,
        uBytes: uPlane,
        vBytes: vPlane,
        uvRowStride: w ~/ 2,
        uvPixelStride: 1,
        sensorOrientation: 90,
      );
      expect(encoded, isNotNull);
      final decoded = img.decodeJpg(base64Decode(encoded!));
      expect(decoded, isNotNull);
      expect(decoded!.width, h);
      expect(decoded.height, w);
    });
  });
}
