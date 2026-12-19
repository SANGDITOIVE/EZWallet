import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'groq_config.dart';

/// Maximum number of AI API slots allowed across different providers.
const int kMaxAiApiSlots = 3;

/// Supported AI provider backends for EZWallet.
enum AiProviderType {
  groq,
  gemini,
  openai,
  openrouter,
  anthropic,
  custom,
}

extension AiProviderTypeX on AiProviderType {
  String get id => name;

  String get displayName {
    switch (this) {
      case AiProviderType.groq:
        return 'Groq';
      case AiProviderType.gemini:
        return 'Google Gemini';
      case AiProviderType.openai:
        return 'OpenAI';
      case AiProviderType.openrouter:
        return 'OpenRouter';
      case AiProviderType.anthropic:
        return 'Anthropic Claude';
      case AiProviderType.custom:
        return 'Custom (OpenAI API)';
    }
  }

  String get keyHint {
    switch (this) {
      case AiProviderType.groq:
        return 'gsk_...';
      case AiProviderType.gemini:
        return 'AIza...';
      case AiProviderType.openai:
        return 'sk-...';
      case AiProviderType.openrouter:
        return 'sk-or-...';
      case AiProviderType.anthropic:
        return 'sk-ant-...';
      case AiProviderType.custom:
        return 'API Key';
    }
  }

  String get defaultTextModel {
    switch (this) {
      case AiProviderType.groq:
        return 'openai/gpt-oss-120b';
      case AiProviderType.gemini:
        return 'gemini-3.5-flash-lite';
      case AiProviderType.openai:
        return 'gpt-6-luna';
      case AiProviderType.openrouter:
        return 'openrouter/free';
      case AiProviderType.anthropic:
        return 'claude-haiku-4-5-20251001';
      case AiProviderType.custom:
        return 'gpt-4o-mini';
    }
  }

  List<String> get fallbackTextModels {
    switch (this) {
      case AiProviderType.groq:
        return const [
          'openai/gpt-oss-120b',
          'openai/gpt-oss-20b',
          'qwen/qwen3.8-27b',
        ];
      case AiProviderType.gemini:
        return const [
          'gemini-3.5-flash-lite',
          'gemini-3.5-flash',
          'gemini-2.5-flash-lite',
          'gemini-2.5-flash',
        ];
      case AiProviderType.openai:
        return const [
          'gpt-6-luna',
          'gpt-6.1-terra',
          'gpt-4o-mini',
          'gpt-4o',
        ];
      case AiProviderType.openrouter:
        return const [
          'openrouter/free',
          'google/gemini-2.5-flash-lite',
          'qwen/qwen3.8-flash',
          'openai/gpt-4o-mini',
        ];
      case AiProviderType.anthropic:
        return const [
          'claude-haiku-4-5-20251001',
          'claude-haiku-5-5',
          'claude-sonnet-4-5',
        ];
      case AiProviderType.custom:
        return const ['gpt-4o-mini'];
    }
  }

  List<String> get fallbackVisionModels {
    switch (this) {
      case AiProviderType.groq:
        return const [
          'qwen/qwen3.8-27b',
          'meta-llama/llama-4-scout-17b-16e-instruct',
          'meta-llama/llama-4-maverick-17b-128e-instruct',
        ];
      case AiProviderType.gemini:
        return const [
          'gemini-3.5-flash-lite',
          'gemini-3.5-flash',
          'gemini-2.5-flash-lite',
          'gemini-2.5-flash',
        ];
      case AiProviderType.openai:
        return const [
          'gpt-6-luna',
          'gpt-6.1-terra',
          'gpt-4o-mini',
          'gpt-4o',
        ];
      case AiProviderType.openrouter:
        return const [
          'openrouter/free',
          'google/gemini-2.5-flash-lite',
          'qwen/qwen3.8-flash',
          'openai/gpt-4o-mini',
        ];
      case AiProviderType.anthropic:
        return const [
          'claude-haiku-4-5-20251001',
          'claude-haiku-5-5',
          'claude-sonnet-4-5',
        ];
      case AiProviderType.custom:
        return const ['gpt-4o-mini'];
    }
  }

  String get defaultEndpoint {
    switch (this) {
      case AiProviderType.groq:
        return 'https://api.groq.com/openai/v1/chat/completions';
      case AiProviderType.gemini:
        return 'https://generativelanguage.googleapis.com/v1beta/models';
      case AiProviderType.openai:
        return 'https://api.openai.com/v1/chat/completions';
      case AiProviderType.openrouter:
        return 'https://openrouter.ai/api/v1/chat/completions';
      case AiProviderType.anthropic:
        return 'https://api.anthropic.com/v1/messages';
      case AiProviderType.custom:
        return '';
    }
  }

  bool get supportsVision => true;

  static AiProviderType fromId(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in AiProviderType.values) {
      if (value.name == normalized) return value;
    }
    return AiProviderType.groq;
  }
}

/// One configured AI API entry (EZWallet supports up to [kMaxAiApiSlots] slots).
class AiApiSlot {
  final String id;
  final AiProviderType provider;
  final String apiKey;
  final String model;
  final String baseUrl;
  final String label;
  final bool enabled;

  const AiApiSlot({
    required this.id,
    required this.provider,
    required this.apiKey,
    this.model = '',
    this.baseUrl = '',
    this.label = '',
    this.enabled = true,
  });

  bool get isConfigured =>
      apiKey.trim().isNotEmpty &&
      (provider != AiProviderType.custom || baseUrl.trim().isNotEmpty);

  String get effectiveLabel {
    final custom = label.trim();
    if (custom.isNotEmpty) return custom;
    return provider.displayName;
  }

  List<String> get textModels {
    final custom = model.trim();
    if (custom.isNotEmpty) {
      return [custom, ...provider.fallbackTextModels.where((m) => m != custom)];
    }
    return provider.fallbackTextModels;
  }

  List<String> get visionModels {
    final custom = model.trim();
    if (custom.isNotEmpty) {
      return [
        custom,
        ...provider.fallbackVisionModels.where((m) => m != custom),
      ];
    }
    return provider.fallbackVisionModels;
  }

  AiApiSlot copyWith({
    String? id,
    AiProviderType? provider,
    String? apiKey,
    String? model,
    String? baseUrl,
    String? label,
    bool? enabled,
  }) {
    return AiApiSlot(
      id: id ?? this.id,
      provider: provider ?? this.provider,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      baseUrl: baseUrl ?? this.baseUrl,
      label: label ?? this.label,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'provider': provider.id,
        'apiKey': apiKey.trim(),
        'model': model.trim(),
        'baseUrl': baseUrl.trim(),
        'label': label.trim(),
        'enabled': enabled,
      };

  static AiApiSlot? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = (raw['id'] ?? '').toString().trim();
    final apiKey = (raw['apiKey'] ?? '').toString().trim();
    if (id.isEmpty || apiKey.isEmpty) return null;
    return AiApiSlot(
      id: id,
      provider: AiProviderTypeX.fromId(raw['provider']?.toString()),
      apiKey: apiKey,
      model: (raw['model'] ?? '').toString().trim(),
      baseUrl: (raw['baseUrl'] ?? '').toString().trim(),
      label: (raw['label'] ?? '').toString().trim(),
      enabled: raw['enabled'] != false,
    );
  }
}

/// Runtime multi-provider AI configuration stored in [SharedPreferences].
/// Supports up to [kMaxAiApiSlots] (3) API slots across different AI providers,
/// while preserving 100% backward compatibility with legacy [GroqConfig].
class AiProviderConfig {
  const AiProviderConfig._();

  static const String prefSlotsJson = 'ezwallet_ai_api_slots';
  static const String prefSlotsCleared = 'ezwallet_ai_api_slots_cleared';
  static const String prefAiEnabled = 'ezwallet_ai_import_enabled';

  /// Loads configured slots (max 3). Falls back to legacy Groq key if no slots
  /// have been explicitly saved or cleared yet.
  static List<AiApiSlot> loadSlots(SharedPreferences? prefs) {
    if (prefs != null) {
      final rawJson = prefs.getString(prefSlotsJson);
      if (rawJson != null && rawJson.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(rawJson);
          if (decoded is List) {
            final parsed = decoded
                .map(AiApiSlot.fromJson)
                .whereType<AiApiSlot>()
                .take(kMaxAiApiSlots)
                .toList();
            if (parsed.isNotEmpty) {
              return parsed;
            }
          }
        } catch (_) {}
      }
      if (prefs.getBool(prefSlotsCleared) == true) {
        return const [];
      }
    }

    // Legacy migration: single Groq API key or build-time GROQ_API_KEY
    final legacyKey = GroqConfig.resolveApiKey(prefs);
    if (legacyKey.isNotEmpty) {
      return [
        AiApiSlot(
          id: 'legacy_groq',
          provider: AiProviderType.groq,
          apiKey: legacyKey,
          label: 'Groq',
          enabled: true,
        ),
      ];
    }
    return const [];
  }

  static List<AiApiSlot> activeSlots(SharedPreferences? prefs) {
    if (!isAiEnabled(prefs)) return const [];
    return loadSlots(prefs)
        .where((s) => s.enabled && s.isConfigured)
        .take(kMaxAiApiSlots)
        .toList();
  }

  static bool hasAnyApiKey(SharedPreferences? prefs) =>
      loadSlots(prefs).any((s) => s.isConfigured);

  static bool hasActiveApi(SharedPreferences? prefs) =>
      activeSlots(prefs).isNotEmpty;

  static bool isAiEnabled(SharedPreferences? prefs) =>
      prefs?.getBool(prefAiEnabled) ?? true;

  static Future<void> setAiEnabled(SharedPreferences prefs, bool enabled) async {
    await prefs.setBool(prefAiEnabled, enabled);
  }

  static Future<void> saveSlots(
    SharedPreferences prefs,
    List<AiApiSlot> slots,
  ) async {
    final trimmed = slots
        .where((s) => s.isConfigured)
        .take(kMaxAiApiSlots)
        .toList(growable: false);
    if (trimmed.isEmpty) {
      await prefs.remove(prefSlotsJson);
      await prefs.setBool(prefSlotsCleared, true);
      await prefs.remove(GroqConfig.prefApiKey);
      await prefs.setBool(GroqConfig.prefKeyCleared, true);
      return;
    }

    final encoded = jsonEncode(trimmed.map((s) => s.toJson()).toList());
    await prefs.setString(prefSlotsJson, encoded);
    await prefs.setBool(prefSlotsCleared, false);

    // Keep legacy Groq pref synced with first Groq slot if present.
    final groqSlot =
        trimmed.where((s) => s.provider == AiProviderType.groq).toList();
    if (groqSlot.isNotEmpty) {
      await prefs.setString(GroqConfig.prefApiKey, groqSlot.first.apiKey);
      await prefs.setBool(GroqConfig.prefKeyCleared, false);
    } else {
      await prefs.remove(GroqConfig.prefApiKey);
      await prefs.setBool(GroqConfig.prefKeyCleared, true);
    }
  }

  /// Adds or updates a slot by [slot.id], enforcing [kMaxAiApiSlots].
  /// Returns `false` if trying to add a 4th slot.
  static Future<bool> upsertSlot(
    SharedPreferences prefs,
    AiApiSlot slot,
  ) async {
    final current = List<AiApiSlot>.from(loadSlots(prefs));
    final idx = current.indexWhere((e) => e.id == slot.id);
    if (idx >= 0) {
      current[idx] = slot;
    } else {
      if (current.length >= kMaxAiApiSlots) return false;
      current.add(slot);
    }
    await saveSlots(prefs, current);
    return true;
  }

  static Future<void> removeSlot(SharedPreferences prefs, String id) async {
    final current = List<AiApiSlot>.from(loadSlots(prefs))
      ..removeWhere((e) => e.id == id);
    await saveSlots(prefs, current);
  }

  static Future<void> clearAllSlots(SharedPreferences prefs) async {
    await saveSlots(prefs, const []);
  }

  /// Infers provider type from common API key prefixes to help users add keys faster.
  static AiProviderType? guessProviderFromKey(String rawKey) {
    final k = rawKey.trim();
    if (k.startsWith('gsk_')) return AiProviderType.groq;
    if (k.startsWith('AIza')) return AiProviderType.gemini;
    if (k.startsWith('sk-ant-')) return AiProviderType.anthropic;
    if (k.startsWith('sk-or-')) return AiProviderType.openrouter;
    if (k.startsWith('sk-')) return AiProviderType.openai;
    return null;
  }

  static String maskApiKey(String key) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return 'v2.auto.drive_not_configured'.tr();
    if (trimmed.length <= 8) return '••••${trimmed.substring(trimmed.length - (trimmed.length >= 2 ? 2 : 0))}';
    return '${trimmed.substring(0, 4)}••••${trimmed.substring(trimmed.length - 4)}';
  }

  static String redactSecrets(String input, [Iterable<String>? extraKeys]) {
    var out = input
        .replaceAll(RegExp(r'gsk_[A-Za-z0-9_-]+'), 'gsk_***REDACTED***')
        .replaceAll(RegExp(r'AIza[A-Za-z0-9_-]+'), 'AIza***REDACTED***')
        .replaceAll(RegExp(r'sk-ant-[A-Za-z0-9_-]+'), 'sk-ant-***REDACTED***')
        .replaceAll(RegExp(r'sk-or-[A-Za-z0-9_-]+'), 'sk-or-***REDACTED***')
        .replaceAll(RegExp(r'sk-[A-Za-z0-9_-]{12,}'), 'sk-***REDACTED***');
    if (extraKeys != null) {
      for (final key in extraKeys) {
        final trimmed = key.trim();
        if (trimmed.length >= 6) {
          out = out.replaceAll(trimmed, '***REDACTED***');
        }
      }
    }
    return out;
  }
}
