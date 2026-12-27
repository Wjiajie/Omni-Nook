import 'package:flutter/foundation.dart';

/// Unified identifier for AI providers supported by Omni-Nook.
/// To add a new provider later, append its enum value here, add a descriptor
/// in [AiProviderRegistry], and register its realtime / LLM driver.
enum AiProviderId {
  google('google', 'Google Gemini'),
  doubao('doubao', '豆包 Doubao'),
  minicpm('minicpm', 'MiniCPM-o 5.5'),
  deepseek('deepseek', 'DeepSeek'),
  customOpenAi('custom_openai', '自定义 OpenAI 兼容');

  const AiProviderId(this.storageKey, this.displayName);

  final String storageKey;
  final String displayName;

  static AiProviderId fromStorageKey(String? raw) {
    return AiProviderId.values.firstWhere(
      (AiProviderId e) => e.storageKey == raw || e.name == raw,
      orElse: () => AiProviderId.google,
    );
  }
}

@immutable
class AiVoiceOption {
  const AiVoiceOption({
    required this.id,
    required this.name,
    required this.description,
  });

  final String id;
  final String name;
  final String description;
}

/// Static capability & default endpoint metadata for a provider.
@immutable
class AiProviderDescriptor {
  const AiProviderDescriptor({
    required this.id,
    required this.displayName,
    required this.shortName,
    required this.supportsRealtime,
    required this.supportsVisionInCall,
    required this.supportsPromptCaching,
    required this.defaultRealtimeUrl,
    required this.defaultRealtimeModel,
    required this.realtimeModelSuggestions,
    required this.defaultRealtimeVoice,
    required this.voiceOptions,
    required this.realtimeOutputSampleRate,
    required this.defaultLlmBaseUrl,
    required this.defaultLlmModel,
    required this.llmModelSuggestions,
    this.defaultRealtimeAppKey = '',
    this.defaultRealtimeResourceId = '',
    this.apiKeyHint = '',
    this.apiKeyPortalHint = '',
    this.networkHint = '',
  });

  final AiProviderId id;
  final String displayName;
  final String shortName;
  final bool supportsRealtime;
  final bool supportsVisionInCall;
  final bool supportsPromptCaching;

  final String defaultRealtimeUrl;
  final String defaultRealtimeModel;
  final List<String> realtimeModelSuggestions;
  final String defaultRealtimeVoice;
  final List<AiVoiceOption> voiceOptions;
  final int realtimeOutputSampleRate;

  final String defaultLlmBaseUrl;
  final String defaultLlmModel;
  final List<String> llmModelSuggestions;

  final String defaultRealtimeAppKey;
  final String defaultRealtimeResourceId;
  final String apiKeyHint;
  final String apiKeyPortalHint;
  final String networkHint;
}

/// Central extensible registry describing every supported AI provider.
abstract final class AiProviderRegistry {
  static const AiProviderDescriptor google = AiProviderDescriptor(
    id: AiProviderId.google,
    displayName: 'Google Gemini',
    shortName: 'Gemini',
    supportsRealtime: true,
    supportsVisionInCall: true,
    supportsPromptCaching: true,
    defaultRealtimeUrl: 'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent',
    defaultRealtimeModel: 'models/gemini-4-live',
    realtimeModelSuggestions: <String>[
      'models/gemini-4-live',
      'models/gemini-live-1',
      'models/gemini-3.8-live',
    ],
    defaultRealtimeVoice: 'Zephyr',
    voiceOptions: <AiVoiceOption>[
      AiVoiceOption(
        id: 'Zephyr',
        name: 'Zephyr（明亮轻柔）',
        description: '默认推荐，清晰自然的陪伴女声',
      ),
      AiVoiceOption(
        id: 'Aoede',
        name: 'Aoede（温和叙事）',
        description: '从容舒适，适合日常聊天与复盘',
      ),
      AiVoiceOption(id: 'Puck', name: 'Puck（元气活力）', description: '轻松俏皮，反应明快'),
      AiVoiceOption(id: 'Kore', name: 'Kore（坚定沉稳）', description: '理性平和，适合计划梳理'),
      AiVoiceOption(
        id: 'Charon',
        name: 'Charon（低沉电台）',
        description: '沉稳磁性男声，适合睡前倾诉',
      ),
    ],
    realtimeOutputSampleRate: 24000,
    defaultLlmBaseUrl: 'https://generativelanguage.googleapis.com/v1beta',
    defaultLlmModel: 'gemini-helium',
    llmModelSuggestions: <String>[
      'gemini-helium',
      'gemini-4-neon',
      'gemini-3.5-flash-lite',
    ],
    apiKeyHint: 'AIzaSy...',
    apiKeyPortalHint: '前往 Google AI Studio (aistudio.google.com/apikey) 创建',
    networkHint: '手机需能访问 Google API（如使用海外网络或代理）',
  );

  static const AiProviderDescriptor doubao = AiProviderDescriptor(
    id: AiProviderId.doubao,
    displayName: '豆包 Doubao',
    shortName: '豆包',
    supportsRealtime: true,
    supportsVisionInCall: false,
    supportsPromptCaching: true,
    defaultRealtimeUrl:
        'wss://openspeech.bytedance.com/api/v3/realtime/dialogue',
    defaultRealtimeModel: 'volc.speech.dialog',
    realtimeModelSuggestions: <String>['volc.speech.dialog'],
    defaultRealtimeVoice: 'zh_female_vv_jupiter_bigtts',
    voiceOptions: <AiVoiceOption>[
      AiVoiceOption(
        id: 'zh_female_vv_jupiter_bigtts',
        name: 'VV 暖心女声',
        description: '豆包端到端实时对话推荐音色',
      ),
      AiVoiceOption(
        id: 'zh_male_yunzhou_jupiter_bigtts',
        name: '云舟 舒朗男声',
        description: '自然亲切的中文男声',
      ),
      AiVoiceOption(
        id: 'zh_female_xiaoxiao_jupiter_bigtts',
        name: '晓晓 轻快女声',
        description: '活泼生动的日常对话音色',
      ),
    ],
    realtimeOutputSampleRate: 24000,
    defaultLlmBaseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
    defaultLlmModel: 'doubao-seed-2-2-turbo-261215',
    llmModelSuggestions: <String>[
      'doubao-seed-2-2-turbo-261215',
      'doubao-seed-2-0-pro',
    ],
    defaultRealtimeAppKey: 'PlgvMymc7f3tQnJ6',
    defaultRealtimeResourceId: 'volc.speech.dialog',
    apiKeyHint: '火山方舟 ARK API Key',
    apiKeyPortalHint: 'LLM Key 见火山方舟控制台；实时语音需额外填写语音 App ID / Access Key',
    networkHint: '国内直连低延迟，无需代理',
  );

  static const AiProviderDescriptor minicpm = AiProviderDescriptor(
    id: AiProviderId.minicpm,
    displayName: 'MiniCPM-o 5.5',
    shortName: 'MiniCPM-o',
    supportsRealtime: true,
    supportsVisionInCall: true,
    supportsPromptCaching: true,
    defaultRealtimeUrl:
        'wss://api.modelbest.cn/v1/realtime?model=MiniCPM-o-5.5&mode=audio',
    defaultRealtimeModel: 'MiniCPM-o-5.5',
    realtimeModelSuggestions: <String>['MiniCPM-o-5.5'],
    defaultRealtimeVoice: 'zh',
    voiceOptions: <AiVoiceOption>[
      AiVoiceOption(
        id: 'zh',
        name: '官方默认中文 (zh)',
        description: '使用云端默认中文参考音色（零额外上传）',
      ),
      AiVoiceOption(
        id: 'zh-female-bright',
        name: '明亮甜美女声',
        description: '轻快灵动，日常聊天首选',
      ),
      AiVoiceOption(
        id: 'zh-female-calm',
        name: '温柔知性女声',
        description: '舒缓柔和，适合晚间倾诉',
      ),
      AiVoiceOption(
        id: 'zh-male-young',
        name: '清爽少年男声',
        description: '阳光自然，元气陪伴',
      ),
      AiVoiceOption(
        id: 'zh-male-deep',
        name: '沉稳磁性男声',
        description: '低沉电台感，安抚解压',
      ),
      AiVoiceOption(id: 'en', name: '官方默认英文 (en)', description: '使用云端默认英文参考音色'),
      AiVoiceOption(id: 'en-female', name: '自然英文女声', description: '清晰英式口语'),
      AiVoiceOption(id: 'en-male', name: '自然英文男声', description: '沉稳英式男声'),
    ],
    realtimeOutputSampleRate: 24000,
    defaultLlmBaseUrl: 'https://api.modelbest.cn/v1',
    defaultLlmModel: 'MiniCPM5-15B-A2.5B',
    llmModelSuggestions: <String>[
      'MiniCPM5-15B-A2.5B',
      'MiniCPM-V-4.7-35B-A3B',
      'MiniCPM5-2B',
      'MiniCPM5-1B',
    ],
    apiKeyHint: 'ModelBest API Key',
    apiKeyPortalHint: '前往 platform.modelbest.cn 控制台申请（支持自建 vLLM-Omni 端点）',
    networkHint: '国内直连，亦支持填写局域网自建 ws:// 端点',
  );

  static const AiProviderDescriptor deepseek = AiProviderDescriptor(
    id: AiProviderId.deepseek,
    displayName: 'DeepSeek',
    shortName: 'DeepSeek',
    supportsRealtime: false,
    supportsVisionInCall: false,
    supportsPromptCaching: true,
    defaultRealtimeUrl: '',
    defaultRealtimeModel: '',
    realtimeModelSuggestions: <String>[],
    defaultRealtimeVoice: '',
    voiceOptions: <AiVoiceOption>[],
    realtimeOutputSampleRate: 24000,
    defaultLlmBaseUrl: 'https://api.deepseek.com',
    defaultLlmModel: 'deepseek-flash',
    llmModelSuggestions: <String>['deepseek-flash', 'deepseek-v4-pro'],
    apiKeyHint: 'sk-...',
    apiKeyPortalHint:
        '前往 DeepSeek 开放平台 (platform.deepseek.com) 创建 API Key，支持自动硬盘前缀缓存降费',
    networkHint: '国内直连低延迟，无需代理',
  );

  static const AiProviderDescriptor customOpenAi = AiProviderDescriptor(
    id: AiProviderId.customOpenAi,
    displayName: '自定义 OpenAI 兼容',
    shortName: '自定义 LLM',
    supportsRealtime: false,
    supportsVisionInCall: false,
    supportsPromptCaching: true,
    defaultRealtimeUrl: '',
    defaultRealtimeModel: '',
    realtimeModelSuggestions: <String>[],
    defaultRealtimeVoice: '',
    voiceOptions: <AiVoiceOption>[],
    realtimeOutputSampleRate: 24000,
    defaultLlmBaseUrl: 'https://api.openai.com/v1',
    defaultLlmModel: 'gpt-4o-mini',
    llmModelSuggestions: <String>['gpt-4o-mini', 'deepseek-chat', 'qwen-plus'],
    apiKeyHint: 'sk-...',
    apiKeyPortalHint: '支持 OpenAI、DeepSeek、阿里云百炼等任何兼容 /chat/completions 服务',
  );

  static const List<AiProviderDescriptor> all = <AiProviderDescriptor>[
    google,
    doubao,
    minicpm,
    deepseek,
    customOpenAi,
  ];

  static const List<AiProviderDescriptor> realtimeProviders =
      <AiProviderDescriptor>[google, doubao, minicpm];

  static const List<AiProviderDescriptor> noteLlmProviders =
      <AiProviderDescriptor>[google, doubao, minicpm, deepseek, customOpenAi];

  static AiProviderDescriptor of(AiProviderId id) {
    return switch (id) {
      AiProviderId.google => google,
      AiProviderId.doubao => doubao,
      AiProviderId.minicpm => minicpm,
      AiProviderId.deepseek => deepseek,
      AiProviderId.customOpenAi => customOpenAi,
    };
  }
}

/// Per-provider user configuration kept independently so switching providers
/// never wipes credentials or customized endpoints of another provider.
@immutable
class ProviderProfileConfig {
  const ProviderProfileConfig({
    required this.providerId,
    this.apiKey = '',
    required this.realtimeUrl,
    required this.realtimeModel,
    required this.realtimeVoice,
    required this.llmBaseUrl,
    required this.llmModel,
    this.realtimeAppId = '',
    this.realtimeAccessKey = '',
    this.realtimeResourceId = '',
    this.realtimeAppKey = '',
    this.referenceVoicePath = '',
  });

  factory ProviderProfileConfig.defaultsFor(AiProviderId id) {
    final desc = AiProviderRegistry.of(id);
    return ProviderProfileConfig(
      providerId: id,
      realtimeUrl: desc.defaultRealtimeUrl,
      realtimeModel: desc.defaultRealtimeModel,
      realtimeVoice: desc.defaultRealtimeVoice,
      llmBaseUrl: desc.defaultLlmBaseUrl,
      llmModel: desc.defaultLlmModel,
      realtimeResourceId: desc.defaultRealtimeResourceId,
      realtimeAppKey: desc.defaultRealtimeAppKey,
    );
  }

  final AiProviderId providerId;

  /// Primary API Key:
  /// - Google: shared by Gemini Live WebSocket & Gemini LLM REST API
  /// - Doubao: Volcano Ark API Key for Doubao LLM (and fallback for Access Key)
  /// - MiniCPM: shared by semantic-v5 WebSocket & ModelBest LLM
  /// - Custom OpenAI: Bearer token for `/chat/completions`
  final String apiKey;

  final String realtimeUrl;
  final String realtimeModel;
  final String realtimeVoice;
  final String llmBaseUrl;
  final String llmModel;

  /// Doubao OpenSpeech V3 realtime credentials (`X-Api-App-ID` / `X-Api-Access-Key`).
  final String realtimeAppId;
  final String realtimeAccessKey;
  final String realtimeResourceId;
  final String realtimeAppKey;

  /// Optional server-side reference voice path (used by MiniCPM-o).
  final String referenceVoicePath;

  AiProviderDescriptor get descriptor => AiProviderRegistry.of(providerId);

  String get effectiveRealtimeAccessKey => realtimeAccessKey.trim().isNotEmpty
      ? realtimeAccessKey.trim()
      : apiKey.trim();

  String get effectiveRealtimeResourceId => realtimeResourceId.trim().isNotEmpty
      ? realtimeResourceId.trim()
      : descriptor.defaultRealtimeResourceId;

  String get effectiveRealtimeAppKey => realtimeAppKey.trim().isNotEmpty
      ? realtimeAppKey.trim()
      : descriptor.defaultRealtimeAppKey;

  bool get hasRealtimeCredentials {
    if (!descriptor.supportsRealtime) return false;
    final url = realtimeUrl.trim();
    if (url.isEmpty ||
        (!url.startsWith('ws://') && !url.startsWith('wss://'))) {
      return false;
    }
    return switch (providerId) {
      AiProviderId.doubao =>
        realtimeAppId.trim().isNotEmpty &&
            effectiveRealtimeAccessKey.isNotEmpty,
      AiProviderId.google || AiProviderId.minicpm => apiKey.trim().isNotEmpty,
      AiProviderId.deepseek || AiProviderId.customOpenAi => false,
    };
  }

  bool get hasLlmCredentials {
    return llmBaseUrl.trim().isNotEmpty &&
        llmModel.trim().isNotEmpty &&
        apiKey.trim().isNotEmpty;
  }

  ProviderProfileConfig copyWith({
    String? apiKey,
    String? realtimeUrl,
    String? realtimeModel,
    String? realtimeVoice,
    String? llmBaseUrl,
    String? llmModel,
    String? realtimeAppId,
    String? realtimeAccessKey,
    String? realtimeResourceId,
    String? realtimeAppKey,
    String? referenceVoicePath,
  }) {
    return ProviderProfileConfig(
      providerId: providerId,
      apiKey: apiKey ?? this.apiKey,
      realtimeUrl: realtimeUrl ?? this.realtimeUrl,
      realtimeModel: realtimeModel ?? this.realtimeModel,
      realtimeVoice: realtimeVoice ?? this.realtimeVoice,
      llmBaseUrl: llmBaseUrl ?? this.llmBaseUrl,
      llmModel: llmModel ?? this.llmModel,
      realtimeAppId: realtimeAppId ?? this.realtimeAppId,
      realtimeAccessKey: realtimeAccessKey ?? this.realtimeAccessKey,
      realtimeResourceId: realtimeResourceId ?? this.realtimeResourceId,
      realtimeAppKey: realtimeAppKey ?? this.realtimeAppKey,
      referenceVoicePath: referenceVoicePath ?? this.referenceVoicePath,
    );
  }

  static Map<AiProviderId, ProviderProfileConfig> defaultProfilesMap() {
    return <AiProviderId, ProviderProfileConfig>{
      for (final AiProviderId id in AiProviderId.values)
        id: ProviderProfileConfig.defaultsFor(id),
    };
  }
}
