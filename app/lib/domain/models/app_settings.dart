import 'package:flutter/foundation.dart';

import 'avatar_models.dart';
import 'provider_models.dart';

/// User-selectable app appearance mode persisted in local preferences.
enum AppThemeMode {
  system('system', '跟随系统'),
  light('light', '白天'),
  dark('dark', '黑夜');

  const AppThemeMode(this.storageKey, this.displayName);

  final String storageKey;
  final String displayName;

  static AppThemeMode fromStorageKey(String? raw) {
    return AppThemeMode.values.firstWhere(
      (AppThemeMode e) => e.storageKey == raw || e.name == raw,
      orElse: () => AppThemeMode.system,
    );
  }
}

@immutable
class AppSettings {
  AppSettings({
    this.defaultAvatar = AvatarSkinType.aura,
    this.defaultNoteStyleId = 'warm_letter',
    this.dailyReminderEnabled = true,
    this.dailyReminderTime = '22:00',
    this.showLiveSubtitle = true,
    this.themeMode = AppThemeMode.system,
    this.activeProvider = AiProviderId.google,
    Map<AiProviderId, ProviderProfileConfig>? providerProfiles,
    this.useSeparateNoteProvider = false,
    this.noteProvider = AiProviderId.google,
    this.enablePromptCaching = true,
    this.enableSilenceGate = true,
  }) : providerProfiles = Map<AiProviderId, ProviderProfileConfig>.unmodifiable(
         <AiProviderId, ProviderProfileConfig>{
           ...ProviderProfileConfig.defaultProfilesMap(),
           ...?providerProfiles,
         },
       );

  final AvatarSkinType defaultAvatar;
  final String defaultNoteStyleId;
  final bool dailyReminderEnabled;
  final String dailyReminderTime;
  final bool showLiveSubtitle;
  final AppThemeMode themeMode;

  /// Primary provider powering realtime full-duplex voice (and daily notes by default).
  final AiProviderId activeProvider;

  /// Independent credential & endpoint profiles keyed by [AiProviderId].
  final Map<AiProviderId, ProviderProfileConfig> providerProfiles;

  /// When false (default), daily note LLM reuses [activeProvider] credentials & endpoint.
  final bool useSeparateNoteProvider;

  /// Selected LLM provider when [useSeparateNoteProvider] is true.
  final AiProviderId noteProvider;

  /// Enables static-prefix ordering plus provider-specific implicit/explicit caching.
  final bool enablePromptCaching;

  /// Drops pure ambient silence frames after hangover to reduce realtime audio token cost.
  final bool enableSilenceGate;

  ProviderProfileConfig profileOf(AiProviderId id) {
    return providerProfiles[id] ?? ProviderProfileConfig.defaultsFor(id);
  }

  ProviderProfileConfig get activeRealtimeConfig => profileOf(activeProvider);

  ProviderProfileConfig get effectiveNoteConfig =>
      useSeparateNoteProvider ? profileOf(noteProvider) : activeRealtimeConfig;

  AppSettings withUpdatedProfile(ProviderProfileConfig profile) {
    final nextMap = Map<AiProviderId, ProviderProfileConfig>.from(
      providerProfiles,
    )..[profile.providerId] = profile;
    return copyWith(providerProfiles: nextMap);
  }

  AppSettings copyWith({
    AvatarSkinType? defaultAvatar,
    String? defaultNoteStyleId,
    bool? dailyReminderEnabled,
    String? dailyReminderTime,
    bool? showLiveSubtitle,
    AppThemeMode? themeMode,
    AiProviderId? activeProvider,
    Map<AiProviderId, ProviderProfileConfig>? providerProfiles,
    bool? useSeparateNoteProvider,
    AiProviderId? noteProvider,
    bool? enablePromptCaching,
    bool? enableSilenceGate,
  }) {
    return AppSettings(
      defaultAvatar: defaultAvatar ?? this.defaultAvatar,
      defaultNoteStyleId: defaultNoteStyleId ?? this.defaultNoteStyleId,
      dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
      dailyReminderTime: dailyReminderTime ?? this.dailyReminderTime,
      showLiveSubtitle: showLiveSubtitle ?? this.showLiveSubtitle,
      themeMode: themeMode ?? this.themeMode,
      activeProvider: activeProvider ?? this.activeProvider,
      providerProfiles: providerProfiles ?? this.providerProfiles,
      useSeparateNoteProvider:
          useSeparateNoteProvider ?? this.useSeparateNoteProvider,
      noteProvider: noteProvider ?? this.noteProvider,
      enablePromptCaching: enablePromptCaching ?? this.enablePromptCaching,
      enableSilenceGate: enableSilenceGate ?? this.enableSilenceGate,
    );
  }
}
