import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// 全局配置：AI 后端 + TTS 语音通道。
class AppConfig {
  // ---- AI 后端 ----
  String provider; // 'deepseek' | 'openai' | 'ollama'（openai=任意 OpenAI 兼容;ollama=本地）
  String baseUrl; // 当 provider=deepseek 时默认 https://api.deepseek.com
  String apiKey;
  String model;
  String reasoningEffort; // 'off' | 'low' | 'medium' | 'high'，思考/推理强度，默认 low
  double temperature;
  int maxTokens;
  String? systemPromptOverride; // 为空则使用角色自带人设

  // ---- 主动消息 ----
  int idleMinutes; // 闲置多少分钟后 AI 主动发消息（前台），默认 20
  bool backgroundProactive; // 是否在后台/锁屏也触发（WorkManager），默认 false

  // ---- TTS ----
  bool ttsEnabled;
  String ttsProvider; // 'local' | 'online'
  String onlineTtsUrl; // 在线 TTS 端点（VOICEVOX / OpenAI TTS 等）
  String onlineTtsKey;
  String onlineTtsVoice; // 在线日语语音标识
  String ttsLang; // 本地语音语言，如 ja-JP / zh-CN
  double ttsRate;
  double ttsPitch;
  bool ttsJapanese; // 是否用日语播报

  static const String deepseekBase = 'https://api.deepseek.com';
  static const String openaiBase = 'https://api.openai.com/v1';
  static const String ollamaBase = 'http://localhost:11434/v1';

  AppConfig({
    this.provider = 'deepseek',
    this.baseUrl = deepseekBase,
    this.apiKey = '',
    this.model = 'deepseek-chat',
    this.reasoningEffort = 'low',
    this.temperature = 0.85,
    this.maxTokens = 800,
    this.systemPromptOverride,
    this.idleMinutes = 20,
    this.backgroundProactive = false,
    this.ttsEnabled = false,
    this.ttsProvider = 'local',
    this.onlineTtsUrl = '',
    this.onlineTtsKey = '',
    this.onlineTtsVoice = '1',
    this.ttsLang = 'ja-JP',
    this.ttsRate = 0.5,
    this.ttsPitch = 1.0,
    this.ttsJapanese = true,
  });

  /// 用于 chat/completions 的实际 base。
  String get chatBaseUrl {
    final b = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (b.endsWith('/chat/completions') || b.endsWith('/v1')) return b;
    return '$b/chat/completions';
  }

  AppConfig copyWith({
    String? provider,
    String? baseUrl,
    String? apiKey,
    String? model,
    String? reasoningEffort,
    double? temperature,
    int? maxTokens,
    String? systemPromptOverride,
    int? idleMinutes,
    bool? backgroundProactive,
    bool? ttsEnabled,
    String? ttsProvider,
    String? onlineTtsUrl,
    String? onlineTtsKey,
    String? onlineTtsVoice,
    String? ttsLang,
    double? ttsRate,
    double? ttsPitch,
    bool? ttsJapanese,
  }) {
    return AppConfig(
      provider: provider ?? this.provider,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      reasoningEffort: reasoningEffort ?? this.reasoningEffort,
      temperature: temperature ?? this.temperature,
      maxTokens: maxTokens ?? this.maxTokens,
      systemPromptOverride:
          systemPromptOverride ?? this.systemPromptOverride,
      idleMinutes: idleMinutes ?? this.idleMinutes,
      backgroundProactive: backgroundProactive ?? this.backgroundProactive,
      ttsEnabled: ttsEnabled ?? this.ttsEnabled,
      ttsProvider: ttsProvider ?? this.ttsProvider,
      onlineTtsUrl: onlineTtsUrl ?? this.onlineTtsUrl,
      onlineTtsKey: onlineTtsKey ?? this.onlineTtsKey,
      onlineTtsVoice: onlineTtsVoice ?? this.onlineTtsVoice,
      ttsLang: ttsLang ?? this.ttsLang,
      ttsRate: ttsRate ?? this.ttsRate,
      ttsPitch: ttsPitch ?? this.ttsPitch,
      ttsJapanese: ttsJapanese ?? this.ttsJapanese,
    );
  }

  Map<String, dynamic> toJson() => {
        'provider': provider,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
        'reasoningEffort': reasoningEffort,
        'temperature': temperature,
        'maxTokens': maxTokens,
        'systemPromptOverride': systemPromptOverride,
        'idleMinutes': idleMinutes,
        'backgroundProactive': backgroundProactive,
        'ttsEnabled': ttsEnabled,
        'ttsProvider': ttsProvider,
        'onlineTtsUrl': onlineTtsUrl,
        'onlineTtsKey': onlineTtsKey,
        'onlineTtsVoice': onlineTtsVoice,
        'ttsLang': ttsLang,
        'ttsRate': ttsRate,
        'ttsPitch': ttsPitch,
        'ttsJapanese': ttsJapanese,
      };

  factory AppConfig.fromJson(Map<String, dynamic> j) => AppConfig(
        provider: j['provider'] ?? 'deepseek',
        baseUrl: j['baseUrl'] ?? deepseekBase,
        apiKey: j['apiKey'] ?? '',
        model: j['model'] ?? 'deepseek-chat',
        reasoningEffort: j['reasoningEffort'] ?? 'low',
        temperature: (j['temperature'] as num?)?.toDouble() ?? 0.85,
        maxTokens: (j['maxTokens'] as num?)?.toInt() ?? 800,
        systemPromptOverride: j['systemPromptOverride'],
        idleMinutes: (j['idleMinutes'] as num?)?.toInt() ?? 20,
        backgroundProactive: j['backgroundProactive'] == true,
        ttsEnabled: j['ttsEnabled'] == true,
        ttsProvider: j['ttsProvider'] ?? 'local',
        onlineTtsUrl: j['onlineTtsUrl'] ?? '',
        onlineTtsKey: j['onlineTtsKey'] ?? '',
        onlineTtsVoice: (j['onlineTtsVoice'] ?? '1').toString(),
        ttsLang: j['ttsLang'] ?? 'ja-JP',
        ttsRate: (j['ttsRate'] as num?)?.toDouble() ?? 0.5,
        ttsPitch: (j['ttsPitch'] as num?)?.toDouble() ?? 1.0,
        ttsJapanese: j['ttsJapanese'] == true,
      );
}

class ConfigStore {
  static const String _key = 'whale_love_config';
  static const String _activeCharKey = 'whale_love_active_char';
  static const String _lastActivityKey = 'whale_love_last_activity_ms';

  static Future<AppConfig> load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_key);
    if (raw == null) return AppConfig();
    try {
      return AppConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return AppConfig();
    }
  }

  static Future<void> save(AppConfig cfg) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_key, jsonEncode(cfg.toJson()));
  }

  static Future<String> loadActiveCharId() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getString(_activeCharKey) ?? 'whale_dafeiyu';
  }

  static Future<void> saveActiveCharId(String id) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_activeCharKey, id);
  }

  static Future<void> saveLastActivity(DateTime t) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt(_lastActivityKey, t.millisecondsSinceEpoch);
  }

  static Future<int> loadLastActivityMs() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getInt(_lastActivityKey) ?? DateTime.now().millisecondsSinceEpoch;
  }
}
