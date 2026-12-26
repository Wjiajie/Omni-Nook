import 'package:flutter/foundation.dart';

import 'avatar_models.dart';

@immutable
class VoicePreset {
  const VoicePreset({
    required this.id,
    required this.name,
    required this.description,
  });

  final String id;
  final String name;
  final String description;

  static const List<VoicePreset> builtins = <VoicePreset>[
    VoicePreset(
      id: 'warm_companion',
      name: '暖阳轻语',
      description: '温和松弛、自然停顿的日常陪伴音色',
    ),
    VoicePreset(
      id: 'crisp_friend',
      name: '清亮挚友',
      description: '干脆利落、富有活力的对话节奏',
    ),
    VoicePreset(id: 'calm_night', name: '深夜电台', description: '低沉舒缓、适合睡前倾诉与复盘'),
  ];
}

@immutable
class ModelConnectionConfig {
  const ModelConnectionConfig({
    this.minicpmRealtimeUrl = defaultMinicpmRealtimeUrl,
    this.minicpmApiKey = '',
    this.summaryLlmBaseUrl = defaultSummaryBaseUrl,
    this.summaryLlmApiKey = '',
    this.summaryLlmModel = defaultSummaryModel,
    this.referenceVoicePath = '',
  });

  static const String defaultMinicpmRealtimeUrl =
      'wss://platform.modelbest.cn/v1/realtime?duplex=1';
  static const String defaultSummaryBaseUrl = 'https://api.openai.com/v1';
  static const String defaultSummaryModel = 'gpt-4o-mini';

  final String minicpmRealtimeUrl;
  final String minicpmApiKey;
  final String summaryLlmBaseUrl;
  final String summaryLlmApiKey;
  final String summaryLlmModel;
  final String referenceVoicePath;

  bool get hasRealtimeCredentials =>
      minicpmRealtimeUrl.trim().isNotEmpty && minicpmApiKey.trim().isNotEmpty;

  bool get hasSummaryCredentials =>
      summaryLlmBaseUrl.trim().isNotEmpty &&
      summaryLlmApiKey.trim().isNotEmpty &&
      summaryLlmModel.trim().isNotEmpty;

  ModelConnectionConfig copyWith({
    String? minicpmRealtimeUrl,
    String? minicpmApiKey,
    String? summaryLlmBaseUrl,
    String? summaryLlmApiKey,
    String? summaryLlmModel,
    String? referenceVoicePath,
  }) {
    return ModelConnectionConfig(
      minicpmRealtimeUrl: minicpmRealtimeUrl ?? this.minicpmRealtimeUrl,
      minicpmApiKey: minicpmApiKey ?? this.minicpmApiKey,
      summaryLlmBaseUrl: summaryLlmBaseUrl ?? this.summaryLlmBaseUrl,
      summaryLlmApiKey: summaryLlmApiKey ?? this.summaryLlmApiKey,
      summaryLlmModel: summaryLlmModel ?? this.summaryLlmModel,
      referenceVoicePath: referenceVoicePath ?? this.referenceVoicePath,
    );
  }
}

@immutable
class AppSettings {
  const AppSettings({
    this.defaultAvatar = AvatarSkinType.aura,
    this.voicePresetId = 'warm_companion',
    this.defaultNoteStyleId = 'warm_letter',
    this.dailyReminderEnabled = true,
    this.dailyReminderTime = '22:00',
    this.showLiveSubtitle = true,
    this.demoModeEnabled = false,
    this.connection = const ModelConnectionConfig(),
  });

  final AvatarSkinType defaultAvatar;
  final String voicePresetId;
  final String defaultNoteStyleId;
  final bool dailyReminderEnabled;
  final String dailyReminderTime;
  final bool showLiveSubtitle;
  final bool demoModeEnabled;
  final ModelConnectionConfig connection;

  AppSettings copyWith({
    AvatarSkinType? defaultAvatar,
    String? voicePresetId,
    String? defaultNoteStyleId,
    bool? dailyReminderEnabled,
    String? dailyReminderTime,
    bool? showLiveSubtitle,
    bool? demoModeEnabled,
    ModelConnectionConfig? connection,
  }) {
    return AppSettings(
      defaultAvatar: defaultAvatar ?? this.defaultAvatar,
      voicePresetId: voicePresetId ?? this.voicePresetId,
      defaultNoteStyleId: defaultNoteStyleId ?? this.defaultNoteStyleId,
      dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
      dailyReminderTime: dailyReminderTime ?? this.dailyReminderTime,
      showLiveSubtitle: showLiveSubtitle ?? this.showLiveSubtitle,
      demoModeEnabled: demoModeEnabled ?? this.demoModeEnabled,
      connection: connection ?? this.connection,
    );
  }
}
