import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../../domain/models/provider_models.dart';
import '../cache/prompt_cache_optimizer.dart';

class LlmCompletionResult {
  const LlmCompletionResult({required this.text, this.cacheMetrics});

  final String text;
  final CacheUsageMetrics? cacheMetrics;
}

/// Multi-provider LLM client unifying:
/// - Google Gemini native REST API (`generateContent` + explicit/implicit `cachedContents`)
/// - Doubao Volcengine Ark (`POST /responses` prefix caching + `previous_response_id` with
///   graceful fallback to `/chat/completions`)
/// - OpenAI-compatible endpoints (MiniCPM-o / DeepSeek / Qwen / OpenAI)
class LlmProviderClient {
  LlmProviderClient({
    http.Client? httpClient,
    PromptCacheOptimizer? cacheOptimizer,
  }) : _http = httpClient ?? http.Client(),
       _cacheOptimizer = cacheOptimizer ?? PromptCacheOptimizer();

  final http.Client _http;
  final PromptCacheOptimizer _cacheOptimizer;

  Future<LlmCompletionResult> generate({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    bool enablePromptCaching = true,
  }) {
    if (!config.hasLlmCredentials) {
      throw StateError(
        '尚未配置 ${config.descriptor.displayName} 的 API Key 或模型信息，请前往设置页填写。',
      );
    }
    return switch (config.providerId) {
      AiProviderId.google => _generateGemini(
        config: config,
        prompt: prompt,
        enablePromptCaching: enablePromptCaching,
      ),
      AiProviderId.doubao => _generateDoubaoArk(
        config: config,
        prompt: prompt,
        enablePromptCaching: enablePromptCaching,
      ),
      AiProviderId.deepseek => _generateDeepSeek(
        config: config,
        prompt: prompt,
        enablePromptCaching: enablePromptCaching,
      ),
      AiProviderId.minicpm ||
      AiProviderId.customOpenAi => _generateOpenAiCompat(
        config: config,
        prompt: prompt,
        enablePromptCaching: enablePromptCaching,
      ),
    };
  }

  Future<({bool ok, String message})> testConnectivity(
    ProviderProfileConfig config,
  ) async {
    if (!config.hasLlmCredentials) {
      return (
        ok: false,
        message: '请先填写 ${config.descriptor.displayName} 的 API Key 与模型名',
      );
    }

    try {
      final base = _trimSlash(config.llmBaseUrl);
      final isGoogle = config.providerId == AiProviderId.google;
      final uri = Uri.parse('$base/models');
      final headers = isGoogle
          ? <String, String>{'x-goog-api-key': config.apiKey.trim()}
          : <String, String>{'Authorization': 'Bearer ${config.apiKey.trim()}'};

      final response = await _http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return (
          ok: true,
          message:
              '${config.descriptor.displayName} 连通正常（HTTP ${response.statusCode}）',
        );
      }
      final detail = _extractErrorMessage(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      return (
        ok: false,
        message:
            '${config.descriptor.displayName} 返回 HTTP ${response.statusCode}'
            '${detail != null ? "：$detail" : "，请核对 API Key 与地址"}',
      );
    } catch (e) {
      return (ok: false, message: '网络请求失败：$e');
    }
  }

  // ── Google Gemini Native REST + Explicit/Implicit Caching ──────────────────

  Future<LlmCompletionResult> _generateGemini({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required bool enablePromptCaching,
  }) async {
    final base = _trimSlash(config.llmBaseUrl);
    final rawModel = config.llmModel.trim();
    final cleanModel = rawModel.startsWith('models/')
        ? rawModel.substring('models/'.length)
        : rawModel;
    final modelPath = 'models/$cleanModel';
    final strategy = _cacheOptimizer.strategyFor(AiProviderId.google);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'x-goog-api-key': config.apiKey.trim(),
    };

    String? explicitCacheName;
    var reusedHandle = false;
    final fingerprint = _cacheOptimizer.computeFingerprint(
      prompt.cacheablePrefix,
    );

    if (_cacheOptimizer.shouldCreateExplicitCache(
      providerId: AiProviderId.google,
      enabled: enablePromptCaching,
      prompt: prompt,
    )) {
      final cached = _cacheOptimizer.lookupHandle(
        providerId: AiProviderId.google,
        model: cleanModel,
        fingerprint: fingerprint,
      );
      if (cached != null) {
        explicitCacheName = cached.handleId;
        reusedHandle = true;
      } else {
        explicitCacheName = await _tryCreateGeminiExplicitCache(
          baseUrl: base,
          modelPath: modelPath,
          headers: headers,
          prompt: prompt,
          fingerprint: fingerprint,
          modelId: cleanModel,
        );
      }
    }

    final dynamicUserContent = prompt.dynamicSuffix.trim().isNotEmpty
        ? prompt.dynamicSuffix.trim()
        : '请根据上述上下文生成每日对话笔记。';

    final body = <String, Object?>{
      if (explicitCacheName != null) ...<String, Object?>{
        'cachedContent': explicitCacheName,
        'contents': <Map<String, Object?>>[
          <String, Object?>{
            'role': 'user',
            'parts': <Map<String, String>>[
              <String, String>{'text': dynamicUserContent},
            ],
          },
        ],
      } else ...<String, Object?>{
        // Implicit Caching relies strictly on invariant systemInstruction prefix.
        'systemInstruction': <String, Object?>{
          'parts': <Map<String, String>>[
            <String, String>{'text': prompt.staticPrefix.trim()},
          ],
        },
        'contents': <Map<String, Object?>>[
          <String, Object?>{
            'role': 'user',
            'parts': <Map<String, String>>[
              if (prompt.semiStaticContext.trim().isNotEmpty)
                <String, String>{'text': prompt.semiStaticContext.trim()},
              <String, String>{'text': dynamicUserContent},
            ],
          },
        ],
      },
      'generationConfig': const <String, Object?>{'temperature': 0.65},
    };

    var response = await _http
        .post(
          Uri.parse('$base/$modelPath:generateContent'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 40));

    // If an explicit cache handle expired remotely, invalidate and retry once implicitly.
    if (explicitCacheName != null &&
        (response.statusCode == 400 || response.statusCode == 404)) {
      _cacheOptimizer.invalidateHandle(
        providerId: AiProviderId.google,
        model: cleanModel,
        fingerprint: fingerprint,
      );
      reusedHandle = false;
      response = await _http
          .post(
            Uri.parse('$base/$modelPath:generateContent'),
            headers: headers,
            body: jsonEncode(<String, Object?>{
              'systemInstruction': <String, Object?>{
                'parts': <Map<String, String>>[
                  <String, String>{'text': prompt.staticPrefix.trim()},
                ],
              },
              'contents': <Map<String, Object?>>[
                <String, Object?>{
                  'role': 'user',
                  'parts': <Map<String, String>>[
                    if (prompt.semiStaticContext.trim().isNotEmpty)
                      <String, String>{'text': prompt.semiStaticContext.trim()},
                    <String, String>{'text': dynamicUserContent},
                  ],
                },
              ],
              'generationConfig': const <String, Object?>{'temperature': 0.65},
            }),
          )
          .timeout(const Duration(seconds: 40));
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Gemini API 错误 HTTP ${response.statusCode}: ${utf8.decode(response.bodyBytes, allowMalformed: true)}',
      );
    }

    final decoded =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;
    final candidates =
        decoded['candidates'] as List<Object?>? ?? const <Object?>[];
    final first = candidates.isNotEmpty
        ? candidates.first as Map<String, Object?>
        : const <String, Object?>{};
    final content =
        first['content'] as Map<String, Object?>? ?? const <String, Object?>{};
    final parts = content['parts'] as List<Object?>? ?? const <Object?>[];
    final text = parts
        .whereType<Map<String, Object?>>()
        .map((Map<String, Object?> p) => p['text'] as String? ?? '')
        .join()
        .trim();

    if (text.isEmpty) {
      throw Exception('Gemini 返回内容为空');
    }

    return LlmCompletionResult(
      text: text,
      cacheMetrics: strategy.parseUsageMetrics(
        decoded,
        explicitCacheReused: reusedHandle,
      ),
    );
  }

  Future<String?> _tryCreateGeminiExplicitCache({
    required String baseUrl,
    required String modelPath,
    required Map<String, String> headers,
    required StructuredPromptPayload prompt,
    required String fingerprint,
    required String modelId,
  }) async {
    try {
      final response = await _http
          .post(
            Uri.parse('$baseUrl/cachedContents'),
            headers: headers,
            body: jsonEncode(<String, Object?>{
              'model': modelPath,
              'ttl': '300s',
              'systemInstruction': <String, Object?>{
                'parts': <Map<String, String>>[
                  <String, String>{'text': prompt.staticPrefix.trim()},
                ],
              },
              if (prompt.semiStaticContext.trim().isNotEmpty)
                'contents': <Map<String, Object?>>[
                  <String, Object?>{
                    'role': 'user',
                    'parts': <Map<String, String>>[
                      <String, String>{'text': prompt.semiStaticContext.trim()},
                    ],
                  },
                ],
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;
      final name = decoded['name'] as String?;
      if (name != null && name.isNotEmpty) {
        _cacheOptimizer.storeHandle(
          providerId: AiProviderId.google,
          model: modelId,
          fingerprint: fingerprint,
          handleId: name,
        );
        return name;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ── Doubao Volcengine Ark Responses API + Fallback Chat Completions ───────

  Future<LlmCompletionResult> _generateDoubaoArk({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required bool enablePromptCaching,
  }) async {
    final base = _trimSlash(config.llmBaseUrl);
    final model = config.llmModel.trim();
    final strategy = _cacheOptimizer.strategyFor(
      AiProviderId.doubao,
    ) as DoubaoArkCacheStrategy;
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${config.apiKey.trim()}',
    };

    final fingerprint = _cacheOptimizer.computeFingerprint(
      prompt.cacheablePrefix,
    );
    final cachedHandle = enablePromptCaching
        ? _cacheOptimizer.lookupHandle(
            providerId: AiProviderId.doubao,
            model: model,
            fingerprint: fingerprint,
          )
        : null;

    final dynamicText = prompt.dynamicSuffix.trim().isNotEmpty
        ? prompt.dynamicSuffix.trim()
        : '请根据上述上下文生成每日对话笔记。';

    final cachingFields = strategy.buildResponsesCachingBody(
      enabled: enablePromptCaching,
      previousResponseId: cachedHandle?.handleId,
    );

    final responsesBody = <String, Object?>{
      'model': model,
      ...cachingFields,
      'input': cachedHandle != null
          ? <Map<String, Object?>>[
              <String, Object?>{'role': 'user', 'content': dynamicText},
            ]
          : <Map<String, Object?>>[
              <String, Object?>{
                'role': 'system',
                'content': prompt.staticPrefix.trim(),
              },
              <String, Object?>{
                'role': 'user',
                'content': prompt.semiStaticContext.trim().isNotEmpty
                    ? '${prompt.semiStaticContext.trim()}\n\n$dynamicText'
                    : dynamicText,
              },
            ],
    };

    try {
      final response = await _http
          .post(
            Uri.parse('$base/responses'),
            headers: headers,
            body: jsonEncode(responsesBody),
          )
          .timeout(const Duration(seconds: 40));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;
        final text = _extractResponsesOutputText(decoded);
        final responseId = decoded['id'] as String?;
        if (enablePromptCaching &&
            responseId != null &&
            responseId.isNotEmpty) {
          _cacheOptimizer.storeHandle(
            providerId: AiProviderId.doubao,
            model: model,
            fingerprint: fingerprint,
            handleId: responseId,
          );
        }
        if (text.isNotEmpty) {
          return LlmCompletionResult(
            text: text,
            cacheMetrics: strategy.parseUsageMetrics(
              decoded,
              explicitCacheReused: cachedHandle != null,
            ),
          );
        }
      } else if (response.statusCode != 404 && response.statusCode != 400) {
        throw Exception(
          '豆包方舟 API 错误 HTTP ${response.statusCode}: ${response.body}',
        );
      } else if (cachedHandle != null) {
        _cacheOptimizer.invalidateHandle(
          providerId: AiProviderId.doubao,
          model: model,
          fingerprint: fingerprint,
        );
      }
    } catch (e) {
      if (e is Exception && e.toString().contains('豆包方舟 API 错误')) {
        rethrow;
      }
      // Fall through cleanly to OpenAI-compatible /chat/completions.
    }

    return _generateOpenAiCompat(
      config: config,
      prompt: prompt,
      enablePromptCaching: enablePromptCaching,
    );
  }

  String _extractResponsesOutputText(Map<String, Object?> decoded) {
    final direct = decoded['output_text'];
    if (direct is String && direct.trim().isNotEmpty) {
      return direct.trim();
    }
    final output = decoded['output'];
    if (output is List) {
      final buf = StringBuffer();
      for (final item in output) {
        if (item is! Map) continue;
        final content = item['content'];
        if (content is List) {
          for (final part in content) {
            if (part is Map && part['text'] is String) {
              buf.write(part['text']);
            }
          }
        }
      }
      return buf.toString().trim();
    }
    return '';
  }

  // ── DeepSeek Latest 2026 API (deepseek-flash / deepseek-v4-pro) ────────────

  Future<LlmCompletionResult> _generateDeepSeek({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required bool enablePromptCaching,
  }) async {
    final base = _trimSlash(config.llmBaseUrl);
    final model = config.llmModel.trim();
    final isFlashModel = model.toLowerCase().contains('flash');
    final strategy = _cacheOptimizer.strategyFor(AiProviderId.deepseek);
    final dynamicText = prompt.dynamicSuffix.trim().isNotEmpty
        ? prompt.dynamicSuffix.trim()
        : '请根据上述上下文生成每日对话笔记。';

    final userContent = prompt.semiStaticContext.trim().isNotEmpty
        ? '${prompt.semiStaticContext.trim()}\n\n$dynamicText'
        : dynamicText;

    // Per official DeepSeek 2026 API docs (`api-docs.deepseek.com/api/create-chat-completion`):
    // - `deepseek-flash`: disable thinking for fast, low-cost note generation & honor temperature.
    // - `deepseek-v4-pro`: omit `thinking` & `temperature` (temperature has no effect in thinking mode).
    final requestBody = <String, Object?>{
      'model': model,
      if (isFlashModel) ...<String, Object?>{
        'thinking': const <String, String>{'type': 'disabled'},
        'temperature': 0.65,
      },
      'messages': <Map<String, String>>[
        <String, String>{
          'role': 'system',
          'content': prompt.staticPrefix.trim(),
        },
        <String, String>{'role': 'user', 'content': userContent},
      ],
    };

    final response = await _http
        .post(
          Uri.parse('$base/chat/completions'),
          headers: <String, String>{
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${config.apiKey.trim()}',
          },
          body: jsonEncode(requestBody),
        )
        .timeout(const Duration(seconds: 60));

    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = _extractErrorMessage(bodyText) ?? bodyText;
      throw Exception('DeepSeek API 错误 HTTP ${response.statusCode}: $detail');
    }

    final decoded = jsonDecode(bodyText) as Map<String, Object?>;
    final choices = decoded['choices'] as List<Object?>? ?? const <Object?>[];
    final first = choices.isNotEmpty
        ? choices.first as Map<String, Object?>
        : const <String, Object?>{};
    final message =
        first['message'] as Map<String, Object?>? ?? const <String, Object?>{};
    // Extract ONLY `content`; never leak `reasoning_content` into daily notes.
    final rawText = (message['content'] as String? ?? '').trim();
    if (rawText.isEmpty) {
      throw Exception('DeepSeek 返回内容为空');
    }

    return LlmCompletionResult(
      text: rawText,
      cacheMetrics: strategy.parseUsageMetrics(decoded),
    );
  }

  // ── Standard OpenAI-Compatible Chat Completions (Static Prefix First) ────

  Future<LlmCompletionResult> _generateOpenAiCompat({
    required ProviderProfileConfig config,
    required StructuredPromptPayload prompt,
    required bool enablePromptCaching,
  }) async {
    final base = _trimSlash(config.llmBaseUrl);
    final strategy = _cacheOptimizer.strategyFor(config.providerId);
    final dynamicText = prompt.dynamicSuffix.trim().isNotEmpty
        ? prompt.dynamicSuffix.trim()
        : '请根据上述上下文生成每日对话笔记。';

    final userContent = prompt.semiStaticContext.trim().isNotEmpty
        ? '${prompt.semiStaticContext.trim()}\n\n$dynamicText'
        : dynamicText;

    final response = await _http
        .post(
          Uri.parse('$base/chat/completions'),
          headers: <String, String>{
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${config.apiKey.trim()}',
          },
          body: jsonEncode(<String, Object?>{
            'model': config.llmModel.trim(),
            'temperature': 0.65,
            'messages': <Map<String, String>>[
              <String, String>{
                'role': 'system',
                'content': prompt.staticPrefix.trim(),
              },
              <String, String>{'role': 'user', 'content': userContent},
            ],
          }),
        )
        .timeout(const Duration(seconds: 60));

    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = _extractErrorMessage(bodyText) ?? bodyText;
      final hint =
          response.statusCode == 404 &&
              config.providerId == AiProviderId.minicpm
          ? '（提示：ModelBest 文本笔记推荐使用 MiniCPM5-15B-A2.5B）'
          : '';
      throw Exception(
        '${config.descriptor.displayName} API 错误 HTTP ${response.statusCode}: $detail$hint',
      );
    }

    final decoded = jsonDecode(bodyText) as Map<String, Object?>;
    final choices = decoded['choices'] as List<Object?>? ?? const <Object?>[];
    final first = choices.isNotEmpty
        ? choices.first as Map<String, Object?>
        : const <String, Object?>{};
    final message =
        first['message'] as Map<String, Object?>? ?? const <String, Object?>{};
    final rawText = (message['content'] as String? ?? '').trim();
    if (rawText.isEmpty) {
      throw Exception('${config.descriptor.displayName} 返回内容为空');
    }

    return LlmCompletionResult(
      text: rawText,
      cacheMetrics: strategy.parseUsageMetrics(decoded),
    );
  }

  /// Generates an L2-normalized semantic embedding vector via the configured
  /// provider when supported, returning `null` gracefully offline or on failure
  /// so Hybrid RAG seamlessly degrades to local SQLite FTS5 BM25 search.
  Future<List<double>?> embedText({
    required ProviderProfileConfig config,
    required String text,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty || !config.hasLlmCredentials) return null;

    try {
      final base = _trimSlash(config.llmBaseUrl);
      if (config.providerId == AiProviderId.google) {
        final response = await _http
            .post(
              Uri.parse('$base/models/text-embedding-004:embedContent'),
              headers: <String, String>{
                'Content-Type': 'application/json',
                'x-goog-api-key': config.apiKey.trim(),
              },
              body: jsonEncode(<String, Object?>{
                'model': 'models/text-embedding-004',
                'content': <String, Object?>{
                  'parts': <Map<String, String>>[
                    <String, String>{'text': cleaned},
                  ],
                },
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          return null;
        }
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map && decoded['embedding'] is Map) {
          final values = (decoded['embedding'] as Map)['values'];
          if (values is List) {
            return _normalizeEmbedding(values);
          }
        }
        return null;
      }

      // OpenAI-compatible / Volcengine Ark embeddings endpoint.
      if (config.providerId == AiProviderId.customOpenAi ||
          config.providerId == AiProviderId.doubao) {
        final embedModel = config.providerId == AiProviderId.doubao
            ? 'doubao-embedding-text-240715'
            : 'text-embedding-3-small';
        final response = await _http
            .post(
              Uri.parse('$base/embeddings'),
              headers: <String, String>{
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${config.apiKey.trim()}',
              },
              body: jsonEncode(<String, Object?>{
                'model': embedModel,
                'input': cleaned,
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          return null;
        }
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map &&
            decoded['data'] is List &&
            (decoded['data'] as List).isNotEmpty) {
          final first = (decoded['data'] as List).first;
          if (first is Map && first['embedding'] is List) {
            return _normalizeEmbedding(first['embedding'] as List<dynamic>);
          }
        }
      }
    } catch (_) {
      // Offline or provider without embeddings -> gracefully fall back to FTS5.
    }
    return null;
  }

  List<double>? _normalizeEmbedding(List<dynamic> raw) {
    if (raw.isEmpty) return null;
    final vec = <double>[];
    var sumSq = 0.0;
    for (final v in raw) {
      final d = (v as num?)?.toDouble() ?? 0.0;
      vec.add(d);
      sumSq += d * d;
    }
    if (sumSq <= 1e-12) return null;
    final invNorm = 1.0 / math.sqrt(sumSq);
    return vec.map((double x) => x * invNorm).toList(growable: false);
  }

  String? _extractErrorMessage(String rawBody) {
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map && err['message'] is String) {
          final msg = (err['message'] as String).trim();
          if (msg.isNotEmpty) return msg;
        }
        if (err is String && err.trim().isNotEmpty) {
          return err.trim();
        }
        if (decoded['message'] is String) {
          final msg = (decoded['message'] as String).trim();
          if (msg.isNotEmpty) return msg;
        }
      }
    } catch (_) {
      // Non-JSON body; ignore structured extraction.
    }
    return null;
  }

  String _trimSlash(String url) => url.trim().replaceAll(RegExp(r'/+$'), '');
}
