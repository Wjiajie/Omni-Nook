import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/models/app_settings.dart';
import '../../domain/models/call_models.dart';
import '../protocol/o5_events.dart';
import 'realtime_session_client.dart';

/// Built-in interactive full-duplex simulation engine so users can experience
/// Omni-Nook's voice-first stage, <150ms barge-in, avatar animations, camera frame
/// acknowledgment, and daily note generation immediately before adding API Keys.
class DemoSessionEngine implements RealtimeSessionClient {
  final StreamController<SessionInboundUpdate> _updates =
      StreamController<SessionInboundUpdate>.broadcast();
  final math.Random _random = math.Random();

  Timer? _speechStreamTimer;
  Timer? _thinkingTimer;
  Timer? _idleAmbientTimer;
  bool _connected = false;
  bool _isSpeaking = false;
  int _turnCounter = 0;
  int _lastSeenFrameTick = -10;
  int _audioUnitCounter = 0;

  @override
  bool get isDemo => true;

  @override
  Stream<SessionInboundUpdate> get updates => _updates.stream;

  @override
  Future<void> connect({
    required ModelConnectionConfig config,
    required List<O5SystemSegment> systemSegments,
    required List<O5ToolDefinition> tools,
  }) async {
    _emit(
      const SessionInboundUpdate(
        connectionState: CallConnectionState.connecting,
        statusBanner: '正在接入本地交互演示引擎（仿真全双工）…',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 260));
    _connected = true;
    _emit(
      const SessionInboundUpdate(
        connectionState: CallConnectionState.connected,
      ),
    );

    _startSimulatedReply('嗨，我在线啦！现在是演示通话模式，你可以随时切形象、开摄像头，或者点底部抽屉打字插话打断我。');
  }

  @override
  Future<void> sendAudioUnit({
    required Uint8List pcm16Mono16k,
    bool forceListen = false,
    String? jpegFrameBase64,
  }) async {
    if (!_connected) {
      return;
    }
    _audioUnitCounter += 1;
    if (forceListen) {
      await triggerBargeIn();
    }
    if (jpegFrameBase64 != null &&
        jpegFrameBase64.isNotEmpty &&
        !_isSpeaking &&
        _audioUnitCounter - _lastSeenFrameTick >= 8) {
      _lastSeenFrameTick = _audioUnitCounter;
      _startSimulatedReply(
        '我看到你刚刚开启了摄像头画面！在真实连接 MiniCPM-o 5.5 时，我会按 1fps 低耗电抽帧陪你边看边聊。',
      );
    }
  }

  @override
  Future<void> sendTextMessage(String text) async {
    if (!_connected) {
      return;
    }
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return;
    }
    if (_isSpeaking) {
      await triggerBargeIn();
    }

    _turnCounter += 1;
    final lower = trimmed.toLowerCase();

    if (trimmed.contains('笔记') ||
        trimmed.contains('总结') ||
        lower.contains('note') ||
        lower.contains('summary')) {
      _thinkingTimer?.cancel();
      _thinkingTimer = Timer(const Duration(milliseconds: 350), () {
        if (!_connected) {
          return;
        }
        _emit(
          SessionInboundUpdate(
            toolCall: O5ToolCallDoneEvent(
              toolCallId: 'demo-tool-$_turnCounter',
              name: 'generate_daily_note',
              argsRaw: '{"reason":"user_requested_in_call"}',
            ),
          ),
        );
      });
      return;
    }

    final reply = _buildContextualReply(trimmed);
    _thinkingTimer?.cancel();
    _thinkingTimer = Timer(const Duration(milliseconds: 420), () {
      if (_connected) {
        _startSimulatedReply(reply);
      }
    });
  }

  String _buildContextualReply(String userText) {
    if (userText.contains('累') ||
        userText.contains('烦') ||
        userText.contains('压力')) {
      return '听起来你今天确实挺耗神的。先别急着赶进度，喝口水歇五分钟，晚点我帮你把今天的思绪整理成一封温暖小结。';
    }
    if (userText.contains('摄像头') ||
        userText.contains('看') ||
        userText.contains('画面')) {
      return '点下方相机图标就能打开右上角画中画小窗，我会自动控制 1fps 省电抽帧，不会把手机跑发烫。';
    }
    if (userText.contains('计划') ||
        userText.contains('工作') ||
        userText.contains('代码')) {
      return '收到！这条想法很清晰，我已经记进今天的本地流水里了；通话结束后你可以切到「极简子弹笔记」一键提炼待办。';
    }
    const replies = <String>[
      '嗯嗯，我在认真听呢。你刚才提到的这点很有意思，要不再多展开讲讲你的想法？',
      '明白你的意思啦！这种感觉特别真实，如果随时想到别的事，直接插话打断我就好。',
      '好呀，我把刚刚聊的重点都记下来了，等会去左上角「每日笔记」就能按你喜欢的文风生成今日小结。',
    ];
    return replies[_turnCounter % replies.length];
  }

  void _startSimulatedReply(String fullText) {
    _speechStreamTimer?.cancel();
    _isSpeaking = true;
    final runes = fullText.runes.toList();
    var cursor = 0;

    _speechStreamTimer = Timer.periodic(const Duration(milliseconds: 65), (
      Timer timer,
    ) {
      if (!_connected || !_isSpeaking) {
        timer.cancel();
        return;
      }
      if (cursor >= runes.length) {
        timer.cancel();
        _isSpeaking = false;
        _emit(
          const SessionInboundUpdate(
            aiTurnFinished: true,
            simulatedAiLevel: 0.0,
          ),
        );
        return;
      }

      final step = math.min(2, runes.length - cursor);
      final chunk = String.fromCharCodes(runes.sublist(cursor, cursor + step));
      cursor += step;

      final wave =
          0.34 +
          0.52 * (0.5 + 0.5 * math.sin(cursor * 0.7)) +
          _random.nextDouble() * 0.14;
      _emit(
        SessionInboundUpdate(
          aiTextDelta: chunk,
          simulatedAiLevel: wave.clamp(0.15, 1.0),
        ),
      );
    });
  }

  @override
  Future<void> sendToolResult({
    required String toolCallId,
    required String result,
  }) async {
    if (!_connected) {
      return;
    }
    _startSimulatedReply(result);
  }

  @override
  Future<void> triggerBargeIn() async {
    _speechStreamTimer?.cancel();
    _thinkingTimer?.cancel();
    _isSpeaking = false;
    _emit(
      const SessionInboundUpdate(
        serverInterrupted: true,
        simulatedAiLevel: 0.0,
      ),
    );
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _isSpeaking = false;
    _speechStreamTimer?.cancel();
    _thinkingTimer?.cancel();
    _idleAmbientTimer?.cancel();
    _emit(
      const SessionInboundUpdate(
        connectionState: CallConnectionState.idle,
        simulatedAiLevel: 0.0,
        simulatedUserLevel: 0.0,
      ),
    );
  }

  void _emit(SessionInboundUpdate update) {
    if (!_updates.isClosed) {
      _updates.add(update);
    }
  }

  Future<void> dispose() async {
    await disconnect();
    await _updates.close();
  }
}
