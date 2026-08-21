import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/app_config.dart';
import '../models/character.dart';
import '../models/message.dart';

/// AI 对话异常。
class AiException implements Exception {
  final String message;
  AiException(this.message);
  @override
  String toString() => message;
}

/// 负责调用 chat/completions，兼容 DeepSeek 官方 API 与任意 OpenAI 兼容接口。
class AiService {
  final http.Client _client;
  AiService({http.Client? client}) : _client = client ?? http.Client();

  /// 发送对话，返回助手完整回复文本。
  Future<String> chat({
    required AppConfig cfg,
    required Character character,
    required List<ChatMessage> history,
    String? userInput,
  }) async {
    if (cfg.apiKey.trim().isEmpty) {
      throw AiException('请先在「设置」中填写 API Key。');
    }
    final base = cfg.chatBaseUrl;
    if (base.isEmpty) {
      throw AiException('请先在「设置」中填写接口地址。');
    }

    // 组装 system 人设。
    final systemPrompt = cfg.systemPromptOverride?.trim().isNotEmpty == true
        ? cfg.systemPromptOverride!.trim()
        : character.systemPrompt.trim().isNotEmpty
            ? character.systemPrompt.trim()
            : _defaultPrompt(character);

    // 历史消息（仅正文，不含心声），保留最近若干条。
    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt},
    ];
    final recent = history.length > 30
        ? history.sublist(history.length - 30)
        : history;
    for (final m in recent) {
      if (m.isThought) continue;
      messages.add({'role': m.role, 'content': m.text});
    }
    if (userInput != null && userInput.trim().isNotEmpty) {
      messages.add({'role': 'user', 'content': userInput.trim()});
    }

    final uri = Uri.parse(base);
    final body = <String, dynamic>{
      'model': cfg.model.trim().isEmpty ? 'deepseek-chat' : cfg.model.trim(),
      'messages': messages,
      'temperature': cfg.temperature,
      'max_tokens': cfg.maxTokens,
      'stream': false,
    };
    // 思考/推理强度：关闭则不发送；否则按 OpenAI 兼容 reasoning_effort 透传。
    if (cfg.reasoningEffort != 'off') {
      body['reasoning_effort'] = cfg.reasoningEffort;
    }

    final http.Response resp;
    try {
      resp = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${cfg.apiKey.trim()}',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 120));
    } on TimeoutException {
      throw AiException('请求超时，请检查网络或接口地址。');
    } on http.ClientException catch (e) {
      throw AiException('网络错误：${e.message}');
    }

    if (resp.statusCode != 200) {
      throw AiException('接口返回 ${resp.statusCode}：${_brief(resp.body)}');
    }
    try {
      final data = jsonDecode(utf8.decode(resp.bodyBytes));
      final content = data['choices']?[0]?['message']?['content'];
      if (content == null) {
        throw AiException('接口响应格式异常：缺少 content。');
      }
      return content.toString().trim();
    } catch (e) {
      if (e is AiException) rethrow;
      throw AiException('解析响应失败：${e.toString()}');
    }
  }

  String _defaultPrompt(Character c) =>
      '你是${c.name}，请扮演${c.name}与用户恋爱聊天，保持人设。';

  /// 从接口拉取可用模型列表（GET {base}/models），返回模型 id 数组。
  /// 兼容 DeepSeek / OpenAI / Ollama(/v1/models) 等 OpenAI 协议接口。
  Future<List<String>> listModels(AppConfig cfg) async {
    final b = cfg.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (b.isEmpty) return [];
    final modelsUrl = b.endsWith('/models') ? b : '$b/models';
    final uri = Uri.parse(modelsUrl);
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (cfg.apiKey.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${cfg.apiKey.trim()}';
    }
    final http.Response resp;
    try {
      resp = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 20));
    } on Exception {
      return [];
    }
    if (resp.statusCode != 200) return [];
    try {
      final data = jsonDecode(utf8.decode(resp.bodyBytes));
      final list = (data['data'] as List?) ?? [];
      return list
          .map((e) => (e as Map<String, dynamic>)['id']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  String _brief(String body) {
    final s = body.trim();
    return s.length > 200 ? s.substring(0, 200) : s;
  }

  void dispose() => _client.close();
}
