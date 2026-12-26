import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models/app_settings.dart';
import '../domain/models/avatar_models.dart';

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

/// Manages non-sensitive preferences in [SharedPreferences] and API Keys in [SecretVault].
class SecureConfigStore {
  SecureConfigStore({SecretVault? secretVault, SharedPreferences? preferences})
    : _secretVault = secretVault ?? FlutterSecureVault(),
      _prefs = preferences;

  final SecretVault _secretVault;
  SharedPreferences? _prefs;

  static const _kDefaultAvatar = 'pref_default_avatar';
  static const _kVoicePresetId = 'pref_voice_preset_id';
  static const _kDefaultNoteStyleId = 'pref_default_note_style_id';
  static const _kDailyReminderEnabled = 'pref_daily_reminder_enabled';
  static const _kDailyReminderTime = 'pref_daily_reminder_time';
  static const _kShowLiveSubtitle = 'pref_show_live_subtitle';
  static const _kDemoModeEnabled = 'pref_demo_mode_enabled';
  static const _kMinicpmRealtimeUrl = 'pref_minicpm_realtime_url';
  static const _kSummaryLlmBaseUrl = 'pref_summary_llm_base_url';
  static const _kSummaryLlmModel = 'pref_summary_llm_model';
  static const _kReferenceVoicePath = 'pref_reference_voice_path';

  static const _kSecretMinicpmKey = 'secret_minicpm_api_key';
  static const _kSecretSummaryKey = 'secret_summary_llm_api_key';

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<AppSettings> load() async {
    final prefs = await _getPrefs();
    final minicpmKey = await _secretVault.read(_kSecretMinicpmKey) ?? '';
    final summaryKey = await _secretVault.read(_kSecretSummaryKey) ?? '';

    return AppSettings(
      defaultAvatar: AvatarSkinType.fromId(prefs.getString(_kDefaultAvatar)),
      voicePresetId: prefs.getString(_kVoicePresetId) ?? 'warm_companion',
      defaultNoteStyleId:
          prefs.getString(_kDefaultNoteStyleId) ?? 'warm_letter',
      dailyReminderEnabled: prefs.getBool(_kDailyReminderEnabled) ?? true,
      dailyReminderTime: prefs.getString(_kDailyReminderTime) ?? '22:00',
      showLiveSubtitle: prefs.getBool(_kShowLiveSubtitle) ?? true,
      demoModeEnabled: prefs.getBool(_kDemoModeEnabled) ?? false,
      connection: ModelConnectionConfig(
        minicpmRealtimeUrl:
            prefs.getString(_kMinicpmRealtimeUrl) ??
            ModelConnectionConfig.defaultMinicpmRealtimeUrl,
        minicpmApiKey: minicpmKey,
        summaryLlmBaseUrl:
            prefs.getString(_kSummaryLlmBaseUrl) ??
            ModelConnectionConfig.defaultSummaryBaseUrl,
        summaryLlmApiKey: summaryKey,
        summaryLlmModel:
            prefs.getString(_kSummaryLlmModel) ??
            ModelConnectionConfig.defaultSummaryModel,
        referenceVoicePath: prefs.getString(_kReferenceVoicePath) ?? '',
      ),
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await _getPrefs();
    await prefs.setString(_kDefaultAvatar, settings.defaultAvatar.id);
    await prefs.setString(_kVoicePresetId, settings.voicePresetId);
    await prefs.setString(_kDefaultNoteStyleId, settings.defaultNoteStyleId);
    await prefs.setBool(_kDailyReminderEnabled, settings.dailyReminderEnabled);
    await prefs.setString(_kDailyReminderTime, settings.dailyReminderTime);
    await prefs.setBool(_kShowLiveSubtitle, settings.showLiveSubtitle);
    await prefs.setBool(_kDemoModeEnabled, settings.demoModeEnabled);
    await prefs.setString(
      _kMinicpmRealtimeUrl,
      settings.connection.minicpmRealtimeUrl.trim(),
    );
    await prefs.setString(
      _kSummaryLlmBaseUrl,
      settings.connection.summaryLlmBaseUrl.trim(),
    );
    await prefs.setString(
      _kSummaryLlmModel,
      settings.connection.summaryLlmModel.trim(),
    );
    await prefs.setString(
      _kReferenceVoicePath,
      settings.connection.referenceVoicePath.trim(),
    );

    final rtKey = settings.connection.minicpmApiKey.trim();
    if (rtKey.isEmpty) {
      await _secretVault.delete(_kSecretMinicpmKey);
    } else {
      await _secretVault.write(_kSecretMinicpmKey, rtKey);
    }

    final sumKey = settings.connection.summaryLlmApiKey.trim();
    if (sumKey.isEmpty) {
      await _secretVault.delete(_kSecretSummaryKey);
    } else {
      await _secretVault.write(_kSecretSummaryKey, sumKey);
    }
  }
}
