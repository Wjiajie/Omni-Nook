import 'package:flutter/foundation.dart';

/// Phase 2 extension slot: modular context provider (`docs/02-architecture-plan.md` §5).
/// Phase 1 mounts CameraFrame & RecentNoteSummary providers; Phase 2 plugs in
/// gyroscope/pedometer/GPS/ambient-light semantic providers without refactoring Core.
@immutable
class ContextFragment {
  const ContextFragment({
    required this.providerId,
    required this.label,
    required this.content,
    required this.capturedAt,
  });

  final String providerId;
  final String label;
  final String content;
  final DateTime capturedAt;
}

abstract interface class ContextProvider {
  String get id;
  Future<ContextFragment?> collect();
}

/// Phase 2 extension slot: asynchronous background task worker (`AgentBus` consumer).
/// Phase 1 mounts `DailyNoteCloudWorker`; Phase 2 plugs in `RemoteAcpCodingWorker`.
@immutable
class BackgroundTaskRequest {
  const BackgroundTaskRequest({
    required this.taskId,
    required this.kind,
    required this.arguments,
  });

  final String taskId;
  final String kind;
  final Map<String, Object?> arguments;
}

@immutable
class BackgroundTaskOutcome {
  const BackgroundTaskOutcome({
    required this.taskId,
    required this.succeeded,
    required this.shortSummary,
    this.bodyRef,
    this.errorMessage,
  });

  final String taskId;
  final bool succeeded;
  final String shortSummary;
  final String? bodyRef;
  final String? errorMessage;
}

abstract interface class BackgroundTaskWorker {
  String get workerId;
  bool canHandle(String kind);
  Future<BackgroundTaskOutcome> execute(BackgroundTaskRequest request);
}

/// Reserved Phase 2 stub for Desktop ACP Bridge (Antigravity / Codex / DeepSeek Harness / Workbuddy).
class RemoteAcpCodingWorkerSlot implements BackgroundTaskWorker {
  @override
  String get workerId => 'remote_acp_bridge_phase2_slot';

  @override
  bool canHandle(String kind) => kind.startsWith('acp.');

  @override
  Future<BackgroundTaskOutcome> execute(BackgroundTaskRequest request) async {
    return BackgroundTaskOutcome(
      taskId: request.taskId,
      succeeded: false,
      shortSummary: '电脑端 ACP Bridge 将在 Phase 2 开放接入。',
      errorMessage: 'Phase 2 feature not enabled in MVP.',
    );
  }
}
