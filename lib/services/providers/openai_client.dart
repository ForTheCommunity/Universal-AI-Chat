import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/ai_platform.dart';
import '../../models/chat_attachment.dart';
import '../../models/provider_type.dart';
import '../../models/thinking_effort.dart';
import 'provider_client.dart';

/// Handles OpenAI, Groq, Mistral, OpenRouter, Ollama, and Custom OpenAI-compatible APIs.
class OpenAiCompatibleClient implements ProviderClient {
  @override
  Stream<ProviderStreamEvent> streamChat({
    required AiPlatform platform,
    required List<WireMessage> messages,
    required ThinkingEffort effectiveEffort,
    List<ToolDefinition> tools = const [],
    RunCancellationToken? cancellationToken,
  }) async* {
    final client = http.Client();
    cancellationToken?.addListener(client.close);

    try {
      final baseUrl = normalizeBaseUrl(
        platform.apiUrl,
        platform.providerType.defaultBaseUrl,
      );
      final uri = Uri.parse('$baseUrl/chat/completions');
      final headers = _buildHeaders(platform);
      final body = _buildRequestBody(
        platform: platform,
        messages: messages,
        effectiveEffort: effectiveEffort,
        tools: tools,
      );

      final request = http.Request('POST', uri)
        ..headers.addAll(headers)
        ..body = jsonEncode(body);

      final response = await client
          .send(request)
          .timeout(Duration(seconds: platform.timeoutSeconds.clamp(10, 300)));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errorBody = await response.stream.bytesToString();
        final parsed = _extractErrorMessage(errorBody, response.statusCode);
        final lower = parsed.toLowerCase();
        final toolUnsupported = tools.isNotEmpty &&
            (lower.contains('tool') ||
                lower.contains('function') ||
                response.statusCode == 400 ||
                response.statusCode == 422);
        yield StreamErrorEvent(parsed, isToolUnsupported: toolUnsupported);
        return;
      }

      if (!platform.stream) {
        final raw = await response.stream.bytesToString();
        yield* _parseNonStreamingResponse(raw);
        return;
      }

      final thinkParser = _InlineThinkTagParser();
      final pendingToolCalls = <int, _ToolCallAccumulator>{};

      final lines = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      await for (final line in lines) {
        if (cancellationToken?.isCancelled ?? false) {
          return;
        }
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith(':')) continue;
        if (!trimmed.startsWith('data:')) continue;

        final data = trimmed.substring(5).trim();
        if (data == '[DONE]') break;

        Map<String, dynamic> chunk;
        try {
          chunk = jsonDecode(data) as Map<String, dynamic>;
        } catch (_) {
          continue;
        }

        if (chunk['error'] != null) {
          final err = chunk['error'];
          final msg = err is Map ? (err['message'] ?? err.toString()) : '$err';
          yield StreamErrorEvent('$msg');
          return;
        }

        final choices = chunk['choices'] as List<dynamic>?;
        if (choices == null || choices.isEmpty) continue;
        final choice = choices.first as Map<String, dynamic>;
        final delta = choice['delta'] as Map<String, dynamic>?;
        if (delta == null) continue;

        final reasoningDelta = (delta['reasoning_content'] ??
            delta['reasoning']) as String?;
        if (reasoningDelta != null && reasoningDelta.isNotEmpty) {
          yield ThinkingDeltaEvent(reasoningDelta);
        }

        final contentDelta = delta['content'] as String?;
        if (contentDelta != null && contentDelta.isNotEmpty) {
          for (final event in thinkParser.feed(contentDelta)) {
            yield event;
          }
        }

        // Support OpenAI-compatible / OpenRouter generated image payloads in delta.images
        final deltaImages = delta['images'] as List<dynamic>?;
        if (deltaImages != null) {
          for (final att in _parseImageEntries(deltaImages)) {
            yield GeneratedAttachmentEvent(att);
          }
        }

        final toolCallDeltas = delta['tool_calls'] as List<dynamic>?;
        if (toolCallDeltas != null) {
          for (final rawTc in toolCallDeltas) {
            final tc = rawTc as Map<String, dynamic>;
            final idx = (tc['index'] as num?)?.toInt() ?? 0;
            final acc = pendingToolCalls.putIfAbsent(
              idx,
              () => _ToolCallAccumulator(),
            );
            final id = tc['id'] as String?;
            if (id != null && id.isNotEmpty) acc.id = id;
            final fn = tc['function'] as Map<String, dynamic>?;
            if (fn != null) {
              final name = fn['name'] as String?;
              if (name != null && name.isNotEmpty) acc.name += name;
              final args = fn['arguments'] as String?;
              if (args != null && args.isNotEmpty) acc.arguments += args;
            }
          }
        }
      }

      for (final event in thinkParser.flush()) {
        yield event;
      }

      if (pendingToolCalls.isNotEmpty) {
        final sortedKeys = pendingToolCalls.keys.toList()..sort();
        final calls = sortedKeys.map((k) {
          final acc = pendingToolCalls[k]!;
          return RequestedToolCall(
            id: acc.id.isEmpty ? 'call_$k' : acc.id,
            name: acc.name,
            argumentsJson: acc.arguments.isEmpty ? '{}' : acc.arguments,
          );
        }).toList();
        yield ToolCallsEvent(calls);
      }

      yield const StreamDoneEvent();
    } catch (e) {
      if (cancellationToken?.isCancelled ?? false) {
        yield const StreamDoneEvent();
      } else {
        yield StreamErrorEvent('Connection error: $e');
      }
    } finally {
      client.close();
    }
  }

  Stream<ProviderStreamEvent> _parseNonStreamingResponse(String raw) async* {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final choices = decoded['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) {
        yield const StreamErrorEvent('Empty response from provider.');
        return;
      }
      final msg =
          (choices.first as Map<String, dynamic>)['message'] as Map<String, dynamic>?;
      if (msg == null) {
        yield const StreamDoneEvent();
        return;
      }

      final reasoning = (msg['reasoning_content'] ?? msg['reasoning']) as String?;
      if (reasoning != null && reasoning.isNotEmpty) {
        yield ThinkingDeltaEvent(reasoning);
      }

      final content = msg['content'] as String?;
      if (content != null && content.isNotEmpty) {
        final parser = _InlineThinkTagParser();
        for (final event in parser.feed(content)) {
          yield event;
        }
        for (final event in parser.flush()) {
          yield event;
        }
      }

      final msgImages = msg['images'] as List<dynamic>?;
      if (msgImages != null) {
        for (final att in _parseImageEntries(msgImages)) {
          yield GeneratedAttachmentEvent(att);
        }
      }

      final toolCallsRaw = msg['tool_calls'] as List<dynamic>?;
      if (toolCallsRaw != null && toolCallsRaw.isNotEmpty) {
        final calls = <RequestedToolCall>[];
        for (var i = 0; i < toolCallsRaw.length; i++) {
          final tc = toolCallsRaw[i] as Map<String, dynamic>;
          final fn = tc['function'] as Map<String, dynamic>? ?? const {};
          calls.add(
            RequestedToolCall(
              id: (tc['id'] as String?) ?? 'call_$i',
              name: (fn['name'] as String?) ?? '',
              argumentsJson: (fn['arguments'] as String?) ?? '{}',
            ),
          );
        }
        yield ToolCallsEvent(calls);
      }

      yield const StreamDoneEvent();
    } catch (e) {
      yield StreamErrorEvent('Failed to parse response: $e');
    }
  }

  @override
  Future<List<String>> fetchModels(AiPlatform platform) async {
    final baseUrl = normalizeBaseUrl(
      platform.apiUrl,
      platform.providerType.defaultBaseUrl,
    );
    final uri = Uri.parse('$baseUrl/models');
    final response = await http
        .get(uri, headers: _buildHeaders(platform))
        .timeout(const Duration(seconds: 15));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_extractErrorMessage(response.body, response.statusCode));
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final data = decoded['data'] as List<dynamic>? ?? const [];
    final ids = data
        .map((e) => (e as Map<String, dynamic>)['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ids;
  }

  Map<String, String> _buildHeaders(AiPlatform platform) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'text/event-stream, application/json',
    };
    if (platform.apiKey.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${platform.apiKey.trim()}';
    }
    if (platform.providerType == ProviderType.openrouter) {
      headers['HTTP-Referer'] = 'https://universal-ai-chat.local';
      headers['X-Title'] = 'Universal AI Chat';
    }
    return headers;
  }

  Map<String, dynamic> _buildRequestBody({
    required AiPlatform platform,
    required List<WireMessage> messages,
    required ThinkingEffort effectiveEffort,
    required List<ToolDefinition> tools,
  }) {
    final wireMessages = <Map<String, dynamic>>[];

    if (platform.systemPrompt.trim().isNotEmpty) {
      wireMessages.add({
        'role': 'system',
        'content': platform.systemPrompt.trim(),
      });
    }

    for (final msg in messages) {
      switch (msg) {
        case WireUserMessage():
          if (msg.attachments.isEmpty) {
            wireMessages.add({'role': 'user', 'content': msg.text});
          } else {
            final parts = <Map<String, dynamic>>[];
            if (msg.text.isNotEmpty) {
              parts.add({'type': 'text', 'text': msg.text});
            }
            for (final att in msg.attachments) {
              if (att.isImage) {
                parts.add({
                  'type': 'image_url',
                  'image_url': {
                    'url': 'data:${att.mimeType};base64,${att.base64Data}',
                  },
                });
              } else {
                final decodedText = _tryDecodeText(att.base64Data);
                if (decodedText != null) {
                  parts.add({
                    'type': 'text',
                    'text': '[Attachment: ${att.name}]\n$decodedText',
                  });
                }
              }
            }
            wireMessages.add({'role': 'user', 'content': parts});
          }
        case WireAssistantMessage():
          final entry = <String, dynamic>{
            'role': 'assistant',
            'content': msg.text.isEmpty ? null : msg.text,
          };
          if (msg.toolCalls.isNotEmpty) {
            entry['tool_calls'] = msg.toolCalls
                .map(
                  (tc) => {
                    'id': tc.id,
                    'type': 'function',
                    'function': {
                      'name': tc.name,
                      'arguments': tc.argumentsJson,
                    },
                  },
                )
                .toList();
          }
          wireMessages.add(entry);
        case WireToolResultMessage():
          wireMessages.add({
            'role': 'tool',
            'tool_call_id': msg.toolCallId,
            'name': msg.toolName,
            'content': msg.output,
          });
      }
    }

    final body = <String, dynamic>{
      'model': platform.model.trim(),
      'messages': wireMessages,
      'stream': platform.stream,
    };

    if (platform.temperature != null) {
      body['temperature'] = platform.temperature;
    }
    if (platform.topP != null) {
      body['top_p'] = platform.topP;
    }
    if (platform.maxTokens != null) {
      body['max_tokens'] = platform.maxTokens;
    }

    if (platform.reasoning &&
        (platform.providerType == ProviderType.openai ||
            platform.providerType == ProviderType.openrouter)) {
      body['reasoning_effort'] = switch (effectiveEffort) {
        ThinkingEffort.minimal || ThinkingEffort.low => 'low',
        ThinkingEffort.medium => 'medium',
        ThinkingEffort.high || ThinkingEffort.max => 'high',
      };
    }

    if (tools.isNotEmpty) {
      body['tools'] = tools
          .map(
            (t) => {
              'type': 'function',
              'function': {
                'name': t.name,
                'description': t.description,
                'parameters': t.parametersSchema,
              },
            },
          )
          .toList();
    }

    return body;
  }

  List<ChatAttachment> _parseImageEntries(List<dynamic> rawImages) {
    final result = <ChatAttachment>[];
    for (var i = 0; i < rawImages.length; i++) {
      final entry = rawImages[i];
      String? dataUrl;
      if (entry is String) {
        dataUrl = entry;
      } else if (entry is Map<String, dynamic>) {
        final imageUrl = entry['image_url'];
        if (imageUrl is Map<String, dynamic>) {
          dataUrl = imageUrl['url']?.toString();
        } else if (entry['url'] != null) {
          dataUrl = entry['url'].toString();
        } else if (entry['b64_json'] != null) {
          dataUrl = 'data:image/png;base64,${entry['b64_json']}';
        }
      }
      if (dataUrl == null || !dataUrl.startsWith('data:')) continue;
      final commaIdx = dataUrl.indexOf(',');
      if (commaIdx <= 5) continue;
      final header = dataUrl.substring(5, commaIdx);
      final base64Data = dataUrl.substring(commaIdx + 1).trim();
      if (base64Data.isEmpty) continue;
      final mime = header.split(';').first.trim();
      final ext = switch (mime.toLowerCase()) {
        'image/jpeg' || 'image/jpg' => 'jpg',
        'image/webp' => 'webp',
        'image/gif' => 'gif',
        _ => 'png',
      };
      final ts = DateTime.now().microsecondsSinceEpoch;
      result.add(
        ChatAttachment(
          id: 'oai_att_${ts}_$i',
          name: 'generated_${i + 1}.$ext',
          mimeType: mime.isEmpty ? 'image/png' : mime,
          base64Data: base64Data,
          sizeBytes: (base64Data.length * 3) ~/ 4,
        ),
      );
    }
    return result;
  }

  String _extractErrorMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map && err['message'] != null) {
          return 'HTTP $statusCode: ${err['message']}';
        }
        if (decoded['message'] != null) {
          return 'HTTP $statusCode: ${decoded['message']}';
        }
      }
    } catch (_) {}
    final trimmed = body.trim();
    if (trimmed.isEmpty) return 'HTTP $statusCode error';
    return 'HTTP $statusCode: ${trimmed.length > 300 ? '${trimmed.substring(0, 300)}…' : trimmed}';
  }

  String? _tryDecodeText(String base64Data) {
    try {
      final bytes = base64Decode(base64Data);
      final text = utf8.decode(bytes, allowMalformed: true);
      return text.length > 32000 ? '${text.substring(0, 32000)}\n...[truncated]' : text;
    } catch (_) {
      return null;
    }
  }
}

class _ToolCallAccumulator {
  String id = '';
  String name = '';
  String arguments = '';
}

/// Splits inline `<think>...</think>` blocks emitted by reasoning models (DeepSeek, QwQ, Ollama)
/// into [ThinkingDeltaEvent] and [TextDeltaEvent] while streaming.
class _InlineThinkTagParser {
  bool _inThink = false;
  String _buffer = '';

  static const _openTag = '<think>';
  static const _closeTag = '</think>';

  List<ProviderStreamEvent> feed(String chunk) {
    _buffer += chunk;
    final events = <ProviderStreamEvent>[];

    while (_buffer.isNotEmpty) {
      final tag = _inThink ? _closeTag : _openTag;
      final idx = _buffer.indexOf(tag);
      if (idx != -1) {
        final before = _buffer.substring(0, idx);
        if (before.isNotEmpty) {
          events.add(_inThink ? ThinkingDeltaEvent(before) : TextDeltaEvent(before));
        }
        _buffer = _buffer.substring(idx + tag.length);
        _inThink = !_inThink;
      } else {
        // Hold back a short suffix in case a tag is split across SSE chunks.
        final keep = tag.length - 1;
        if (_buffer.length > keep) {
          final emit = _buffer.substring(0, _buffer.length - keep);
          _buffer = _buffer.substring(_buffer.length - keep);
          events.add(_inThink ? ThinkingDeltaEvent(emit) : TextDeltaEvent(emit));
        }
        break;
      }
    }
    return events;
  }

  List<ProviderStreamEvent> flush() {
    if (_buffer.isEmpty) return const [];
    final text = _buffer;
    _buffer = '';
    return [_inThink ? ThinkingDeltaEvent(text) : TextDeltaEvent(text)];
  }
}
