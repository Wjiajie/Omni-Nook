import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/models/call_models.dart';

@immutable
class NativeAudioFrameEvent {
  const NativeAudioFrameEvent({
    this.pcm16Chunk,
    this.userRms = 0.0,
    this.aiRms = 0.0,
    this.route,
    this.aecEnabled = true,
  });

  final Uint8List? pcm16Chunk;
  final double userRms;
  final double aiRms;
  final AudioRouteKind? route;
  final bool aecEnabled;
}

/// Platform channel bridge to native full-duplex hardware AEC engines:
/// - iOS: AVAudioSession (.playAndRecord / .voiceChat) + VoiceProcessingIO
/// - Android: AudioManager.MODE_IN_COMMUNICATION + VOICE_COMMUNICATION + AcousticEchoCanceler
class NativeAecBridge {
  NativeAecBridge({MethodChannel? methodChannel, EventChannel? eventChannel})
    : _method = methodChannel ?? const MethodChannel(methodChannelName),
      _events = eventChannel ?? const EventChannel(eventChannelName);

  static const String methodChannelName = 'com.omninook/native_aec';
  static const String eventChannelName = 'com.omninook/native_aec_stream';

  final MethodChannel _method;
  final EventChannel _events;

  final StreamController<NativeAudioFrameEvent> _frameController =
      StreamController<NativeAudioFrameEvent>.broadcast();
  StreamSubscription<dynamic>? _platformSub;
  bool _running = false;
  String? _lastStreamError;

  Stream<NativeAudioFrameEvent> get events => _frameController.stream;
  bool get isRunning => _running;
  String? get lastStreamError => _lastStreamError;

  Future<bool> startCallAudio({
    int inputSampleRate = 16000,
    int playbackSampleRate = 24000,
    bool speakerphone = true,
  }) async {
    if (_running) {
      return true;
    }
    _lastStreamError = null;
    try {
      final result = await _method.invokeMethod<bool>(
        'startCallAudio',
        <String, Object>{
          'sampleRate': inputSampleRate,
          'inputSampleRate': inputSampleRate,
          'playbackSampleRate': playbackSampleRate,
          'speakerphone': speakerphone,
        },
      );
      _running = result ?? true;
      if (_running) {
        await _platformSub?.cancel();
        _platformSub = _events.receiveBroadcastStream().listen(
          _onPlatformEvent,
          onError: (Object error) {
            _lastStreamError = '$error';
          },
        );
      }
      return _running;
    } on MissingPluginException {
      _running = false;
      return false;
    } on PlatformException {
      _running = false;
      return false;
    }
  }

  void _onPlatformEvent(dynamic raw) {
    if (raw is! Map) {
      return;
    }
    final pcm = raw['pcm'];
    final userRms = (raw['userRms'] as num?)?.toDouble() ?? 0.0;
    final aiRms = (raw['aiRms'] as num?)?.toDouble() ?? 0.0;
    final routeName = raw['route'] as String?;
    final aecEnabled = raw['aecEnabled'] as bool? ?? true;

    AudioRouteKind? route;
    switch (routeName) {
      case 'speaker':
        route = AudioRouteKind.speaker;
      case 'earpiece':
        route = AudioRouteKind.earpiece;
      case 'bluetooth':
        route = AudioRouteKind.bluetooth;
      case 'wired':
        route = AudioRouteKind.wired;
    }

    if (!_frameController.isClosed) {
      _frameController.add(
        NativeAudioFrameEvent(
          pcm16Chunk: pcm is Uint8List ? pcm : null,
          userRms: userRms.clamp(0.0, 1.0),
          aiRms: aiRms.clamp(0.0, 1.0),
          route: route,
          aecEnabled: aecEnabled,
        ),
      );
    }
  }

  Future<void> enqueuePlaybackPcm(Uint8List pcm16Mono16k) async {
    if (!_running || pcm16Mono16k.isEmpty) {
      return;
    }
    try {
      await _method.invokeMethod<void>('enqueuePlaybackPcm', <String, Object>{
        'pcm': pcm16Mono16k,
      });
    } on MissingPluginException {
      // Safe no-op.
    } on PlatformException {
      // Safe no-op.
    }
  }

  /// Instantly flushes queued downlink audio buffers on user barge-in (<50ms).
  Future<void> flushPlaybackBuffer() async {
    try {
      await _method.invokeMethod<void>('flushPlaybackBuffer');
    } on MissingPluginException {
      // Safe no-op.
    } on PlatformException {
      // Safe no-op.
    }
  }

  Future<void> setMuted(bool muted) async {
    try {
      await _method.invokeMethod<void>('setMuted', <String, Object>{
        'muted': muted,
      });
    } on MissingPluginException {
      // Safe no-op.
    } on PlatformException {
      // Safe no-op.
    }
  }

  Future<void> setSpeakerphone(bool enabled) async {
    try {
      await _method.invokeMethod<void>('setSpeakerphone', <String, Object>{
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Safe no-op.
    } on PlatformException {
      // Safe no-op.
    }
  }

  Future<String?> getLastAudioError() async {
    try {
      return await _method.invokeMethod<String>('getLastAudioError');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<Map<String, Object?>?> getAudioDiagnostics() async {
    try {
      final raw = await _method.invokeMethod<Object?>('getAudioDiagnostics');
      if (raw is Map) {
        return raw.map((Object? key, Object? value) => MapEntry('$key', value));
      }
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> stopCallAudio() async {
    _running = false;
    await _platformSub?.cancel();
    _platformSub = null;
    try {
      await _method.invokeMethod<void>('stopCallAudio');
    } on MissingPluginException {
      // Safe no-op.
    } on PlatformException {
      // Safe no-op.
    }
  }

  Future<void> dispose() async {
    await stopCallAudio();
    await _frameController.close();
  }
}
