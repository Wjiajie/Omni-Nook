import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models/app_settings.dart';
import '../domain/models/avatar_models.dart';
import '../domain/models/provider_models.dart';

/// Abstracts secure credential persistence so tests can substitute an in-memory vault.
abstract class SecretVault {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureVault implements SecretVault {
  FlutterSecureVault([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on MissingPluginException {
      // Safe no-op in headless unit tests.
    } on PlatformException {
      // Safe no-op if platform keystore unavailable.
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } on MissingPluginException {
      // Safe no-op.
    } on PlatformException {
      // Safe no-op.
    }
  }
}

class InMemorySecretVault implements SecretVault {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}

/// Manages non-sensitive preferences in [SharedPreferences] and per-provider
/// API Keys / Access Keys in [SecretVault] (iOS Keychain / Android Keystore).
class SecureConfigStore {
  SecureConfigStore({SecretVault? secretVault, SharedPreferences? preferences})
    : _secretVault = secretVault ?? FlutterSecureVault(),
      _prefs = preferences;

  final SecretVault _secretVault;
  SharedPreferences? _prefs;

  static const _kDefaultAvatar = 'pref_default_avatar';
  static const _kDefaultNoteStyleId = 'pref_default_note_style_id';
  static const _kDailyReminderEnabled = 'pref_daily_reminder_enabled';
  static const _kDailyReminderTime = 'pref_daily_reminder_time';
  static const _kShowLiveSubtitle = 'pref_show_live_subtitle';
  static const _kThemeMode = 'pref_theme_mode';
  static const _kActiveProvider = 'pref_active_provider';
  static const _kUseSeparateNoteProvider = 'pref_use_separate_note_provider';
  static const _kNoteProvider = 'pref_note_provider';
  static const _kEnablePromptCaching = 'pref_enable_prompt_caching';
  static const _kEnableSilenceGate = 'pref_enable_silence_gate';

  // Legacy keys cleaned/migrated into MiniCPM profile once
  static const _kLegacyMinicpmUrl = 'pref_minicpm_realtime_url';
  static const _kLegacyMinicpmKey = 'secret_minicpm_api_key';
  static const _kOldMinicpmOmniUrl =
      'wss://api.modelbest.cn/v1/realtime?model=MiniCPM-o-5.5&mode=omni';
  static const _kNewMinicpmAudioUrl =
      'wss://api.modelbest.cn/v1/realtime?model=MiniCPM-o-5.5&mode=audio';

  String _prefKey(AiProviderId id, String field) =>
      'pref_provider_${id.storageKey}_$field';

  String _secretApiKey(AiProviderId id) =>
      'secret_provider_${id.storageKey}_api_key';

  String _secretAccessKey(AiProviderId id) =>
      'secret_provider_${id.storageKey}_access_key';

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<AppSettings> load() async {
    final prefs = await _getPrefs();
    final profiles = <AiProviderId, ProviderProfileConfig>{};

    for (final id in AiProviderId.values) {
      final defaults = ProviderProfileConfig.defaultsFor(id);
      var apiKey = await _secretVault.read(_secretApiKey(id)) ?? '';
      final accessKey = await _secretVault.read(_secretAccessKey(id)) ?? '';
      var realtimeUrl =
          prefs.getString(_prefKey(id, 'rt_url')) ?? defaults.realtimeUrl;

      // One-way seamless read of legacy MiniCPM key if new slot is empty
      if (id == AiProviderId.minicpm && apiKey.isEmpty) {
        apiKey = await _secretVault.read(_kLegacyMinicpmKey) ?? '';
        realtimeUrl = prefs.getString(_kLegacyMinicpmUrl) ?? realtimeUrl;
      }

      var llmBaseUrl =
          prefs.getString(_prefKey(id, 'llm_url')) ?? defaults.llmBaseUrl;
      var llmModel =
          prefs.getString(_prefKey(id, 'llm_model')) ?? defaults.llmModel;

      // Migrate broken legacy portal URL / omni default / realtime-only LLM model and persist immediately.
      if (id == AiProviderId.minicpm) {
        final trimmedUrl = realtimeUrl.trim();
        final parsedRt = Uri.tryParse(trimmedUrl);
        final isLegacyBrokenUrl =
            trimmedUrl == _kOldMinicpmOmniUrl ||
            parsedRt?.host == 'platform.modelbest.cn' ||
            trimmedUrl.contains('duplex=1');
        if (isLegacyBrokenUrl) {
          realtimeUrl = _kNewMinicpmAudioUrl;
          await prefs.setString(_prefKey(id, 'rt_url'), realtimeUrl);
          await prefs.remove(_kLegacyMinicpmUrl);
        }
        final parsedLlm = Uri.tryParse(llmBaseUrl.trim());
        final isModelBestLlm =
            parsedLlm?.host == 'api.modelbest.cn' ||
            llmBaseUrl.trim().contains('api.modelbest.cn');
        if (isModelBestLlm &&
            llmModel.trim().toLowerCase() == 'minicpm-o-5.5') {
          llmModel = 'MiniCPM5-15B-A2.5B';
          await prefs.setString(_prefKey(id, 'llm_model'), llmModel);
        }
      }

      profiles[id] = ProviderProfileConfig(
        providerId: id,
        apiKey: apiKey,
        realtimeUrl: realtimeUrl,
        realtimeModel:
            prefs.getString(_prefKey(id, 'rt_model')) ?? defaults.realtimeModel,
        realtimeVoice:
            prefs.getString(_prefKey(id, 'rt_voice')) ?? defaults.realtimeVoice,
        llmBaseUrl: llmBaseUrl,
        llmModel: llmModel,
        realtimeAppId:
            prefs.getString(_prefKey(id, 'rt_app_id')) ??
            defaults.realtimeAppId,
        realtimeAccessKey: accessKey,
        realtimeResourceId:
            prefs.getString(_prefKey(id, 'rt_resource_id')) ??
            defaults.realtimeResourceId,
        realtimeAppKey:
            prefs.getString(_prefKey(id, 'rt_app_key')) ??
            defaults.realtimeAppKey,
        referenceVoicePath:
            prefs.getString(_prefKey(id, 'ref_voice')) ??
            defaults.referenceVoicePath,
      );
    }

    return AppSettings(
      defaultAvatar: AvatarSkinType.fromId(prefs.getString(_kDefaultAvatar)),
      defaultNoteStyleId:
          prefs.getString(_kDefaultNoteStyleId) ?? 'warm_letter',
      dailyReminderEnabled: prefs.getBool(_kDailyReminderEnabled) ?? true,
      dailyReminderTime: prefs.getString(_kDailyReminderTime) ?? '22:00',
      showLiveSubtitle: prefs.getBool(_kShowLiveSubtitle) ?? true,
      themeMode: AppThemeMode.fromStorageKey(prefs.getString(_kThemeMode)),
      activeProvider: AiProviderId.fromStorageKey(
        prefs.getString(_kActiveProvider),
      ),
      providerProfiles: profiles,
      useSeparateNoteProvider:
          prefs.getBool(_kUseSeparateNoteProvider) ?? false,
      noteProvider: AiProviderId.fromStorageKey(
        prefs.getString(_kNoteProvider),
      ),
      enablePromptCaching: prefs.getBool(_kEnablePromptCaching) ?? true,
      enableSilenceGate: prefs.getBool(_kEnableSilenceGate) ?? true,
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await _getPrefs();
    await prefs.setString(_kDefaultAvatar, settings.defaultAvatar.id);
    await prefs.setString(_kDefaultNoteStyleId, settings.defaultNoteStyleId);
    await prefs.setBool(_kDailyReminderEnabled, settings.dailyReminderEnabled);
    await prefs.setString(_kDailyReminderTime, settings.dailyReminderTime);
    await prefs.setBool(_kShowLiveSubtitle, settings.showLiveSubtitle);
    await prefs.setString(_kThemeMode, settings.themeMode.storageKey);
    await prefs.setString(_kActiveProvider, settings.activeProvider.storageKey);
    await prefs.setBool(
      _kUseSeparateNoteProvider,
      settings.useSeparateNoteProvider,
    );
    await prefs.setString(_kNoteProvider, settings.noteProvider.storageKey);
    await prefs.setBool(_kEnablePromptCaching, settings.enablePromptCaching);
    await prefs.setBool(_kEnableSilenceGate, settings.enableSilenceGate);

    for (final profile in settings.providerProfiles.values) {
      final id = profile.providerId;
      await prefs.setString(_prefKey(id, 'rt_url'), profile.realtimeUrl.trim());
      await prefs.setString(
        _prefKey(id, 'rt_model'),
        profile.realtimeModel.trim(),
      );
      await prefs.setString(
        _prefKey(id, 'rt_voice'),
        profile.realtimeVoice.trim(),
      );
      await prefs.setString(_prefKey(id, 'llm_url'), profile.llmBaseUrl.trim());
      await prefs.setString(_prefKey(id, 'llm_model'), profile.llmModel.trim());
      await prefs.setString(
        _prefKey(id, 'rt_app_id'),
        profile.realtimeAppId.trim(),
      );
      await prefs.setString(
        _prefKey(id, 'rt_resource_id'),
        profile.realtimeResourceId.trim(),
      );
      await prefs.setString(
        _prefKey(id, 'rt_app_key'),
        profile.realtimeAppKey.trim(),
      );
      await prefs.setString(
        _prefKey(id, 'ref_voice'),
        profile.referenceVoicePath.trim(),
      );

      final apiKey = profile.apiKey.trim();
      if (apiKey.isEmpty) {
        await _secretVault.delete(_secretApiKey(id));
      } else {
        await _secretVault.write(_secretApiKey(id), apiKey);
      }

      final accessKey = profile.realtimeAccessKey.trim();
      if (accessKey.isEmpty) {
        await _secretVault.delete(_secretAccessKey(id));
      } else {
        await _secretVault.write(_secretAccessKey(id), accessKey);
      }
    }
  }
}
