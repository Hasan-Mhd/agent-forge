import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

/// Optional bring-your-own-key (BYOK) model access. Everything else in the app
/// works offline; this is only used when the learner adds their own key.
///
/// Dart has no official SDK for these providers, so requests are plain HTTPS
/// calls to each provider's documented REST endpoint.
enum LlmProvider {
  anthropic('Anthropic', 'claude-opus-5-5', 'sk-ant-…'),
  openai('OpenAI', 'gpt-5-mini', 'sk-…'),
  gemini('Google Gemini', 'gemini-2.5-flash', 'AIza…');

  const LlmProvider(this.label, this.defaultModel, this.keyHint);
  final String label;
  final String defaultModel;
  final String keyHint;
}

class LlmException implements Exception {
  const LlmException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => statusCode == null ? message : 'HTTP $statusCode: $message';
}

class LlmRequest {
  const LlmRequest({required this.uri, required this.headers, required this.body});

  final Uri uri;
  final Map<String, String> headers;
  final Map<String, Object?> body;
}

/// Builds the provider-specific HTTP request. Pure, so it is unit-tested.
LlmRequest buildRequest({
  required LlmProvider provider,
  required String model,
  required String apiKey,
  required String system,
  required String user,
  int maxTokens = 1024,
}) {
  switch (provider) {
    case LlmProvider.anthropic:
      return LlmRequest(
        uri: Uri.parse('https://api.anthropic.com/v1/messages'),
        headers: {
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01',
          // Required for calls made straight from a browser (the web build).
          if (kIsWeb) 'anthropic-dangerous-direct-browser-access': 'true',
          'content-type': 'application/json',
        },
        body: {
          'model': model,
          'max_tokens': maxTokens,
          if (system.isNotEmpty) 'system': system,
          'messages': [
            {'role': 'user', 'content': user},
          ],
        },
      );
    case LlmProvider.openai:
      return LlmRequest(
        uri: Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: {
          'authorization': 'Bearer $apiKey',
          'content-type': 'application/json',
        },
        body: {
          'model': model,
          'max_completion_tokens': maxTokens,
          'messages': [
            if (system.isNotEmpty) {'role': 'system', 'content': system},
            {'role': 'user', 'content': user},
          ],
        },
      );
    case LlmProvider.gemini:
      return LlmRequest(
        uri: Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/${Uri.encodeComponent(model)}:generateContent'),
        headers: {
          'x-goog-api-key': apiKey,
          'content-type': 'application/json',
        },
        body: {
          if (system.isNotEmpty)
            'systemInstruction': {
              'parts': [
                {'text': system},
              ],
            },
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': user},
              ],
            },
          ],
          'generationConfig': {'maxOutputTokens': maxTokens},
        },
      );
  }
}

/// Extracts the text reply from a provider response body.
String parseResponse(LlmProvider provider, Map<String, Object?> json) {
  String? text;
  switch (provider) {
    case LlmProvider.anthropic:
      final content = json['content'];
      if (content is List) {
        text = content
            .whereType<Map>()
            .where((b) => b['type'] == 'text')
            .map((b) => b['text'] as String? ?? '')
            .join();
      }
      if (json['stop_reason'] == 'refusal' && (text == null || text.isEmpty)) {
        throw const LlmException('The model declined this request (stop_reason: refusal).');
      }
    case LlmProvider.openai:
      final choices = json['choices'];
      if (choices is List && choices.isNotEmpty) {
        text = ((choices.first as Map)['message'] as Map?)?['content'] as String?;
      }
    case LlmProvider.gemini:
      final candidates = json['candidates'];
      if (candidates is List && candidates.isNotEmpty) {
        final parts = (((candidates.first as Map)['content'] as Map?)?['parts']) as List?;
        text = parts?.whereType<Map>().map((p) => p['text'] as String? ?? '').join();
      }
  }
  if (text == null || text.trim().isEmpty) {
    throw const LlmException('The provider returned no text.');
  }
  return text.trim();
}

/// Best-effort error message from a provider error body.
String errorMessage(String body) {
  try {
    final j = jsonDecode(body);
    if (j is Map) {
      final e = j['error'];
      if (e is Map && e['message'] is String) return e['message'] as String;
      if (e is String) return e;
    }
  } on FormatException {
    // fall through
  }
  return body.length > 200 ? '${body.substring(0, 200)}…' : body;
}

class LlmClient {
  LlmClient(this._http);

  final http.Client _http;

  Future<String> complete({
    required LlmProvider provider,
    required String model,
    required String apiKey,
    required String system,
    required String user,
    int maxTokens = 1024,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    if (apiKey.trim().isEmpty) throw const LlmException('No API key saved.');
    final req = buildRequest(
      provider: provider,
      model: model.trim().isEmpty ? provider.defaultModel : model.trim(),
      apiKey: apiKey.trim(),
      system: system,
      user: user,
      maxTokens: maxTokens,
    );
    final http.Response res;
    try {
      res = await _http
          .post(req.uri, headers: req.headers, body: jsonEncode(req.body))
          .timeout(timeout);
    } on Exception catch (e) {
      throw LlmException('Network error: $e');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw LlmException(errorMessage(res.body), statusCode: res.statusCode);
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, Object?>) throw const LlmException('Unexpected response format.');
    return parseResponse(provider, decoded);
  }
}
