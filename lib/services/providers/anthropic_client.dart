import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/ai_platform.dart';
import '../../models/thinking_effort.dart';
import 'provider_client.dart';

/// Handles Anthropic Claude Messages API with SSE streaming, extended thinking,
/// vision attachments, and native tool calling.
class AnthropicClient implements ProviderClient {
  static const _anthropicVersion = '2023-06-01';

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
      final uri = Uri.parse('$baseUrl/messages');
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
        final errBody = await response.stream.bytesToString();
        final parsed = _extractError(errBody, response.statusCode);
        final toolUnsupported = tools.isNotEmpty &&
            (parsed.toLowerCase().contains('tool') || response.statusCode == 400);
        yield StreamErrorEvent(parsed, isToolUnsupported: toolUnsupported);
        return;
      }

      if (!platform.stream) {
        final raw = await response.stream.bytesToString();
        yield* _parseNonStreaming(raw);
        return;
      }

      final activeToolCalls = <int, _AnthropicToolBuilder>{};
      final completedToolCalls = <RequestedToolCall>[];

      final lines = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      await for (final line in lines) {
        if (cancellationToken?.isCancelled ?? false) return;
        final trimmed = line.trim();
        if (!trimmed.startsWith('data:')) continue;
        final data = trimmed.substring(5).trim();
        if (data.isEmpty) continue;

        Map<String, dynamic> event;
        try {
          event = jsonDecode(data) as Map<String, dynamic>;
        } catch (_) {
          continue;
        }

        final type = event['type'] as String?;
        switch (type) {
          case 'content_block_start':
            final index = (event['index'] as num?)?.toInt() ?? 0;
            final block = event['content_block'] as Map<String, dynamic>?;
            if (block != null && block['type'] == 'tool_use') {
              activeToolCalls[index] = _AnthropicToolBuilder(
                id: block['id']?.toString() ?? 'tool_$index',
                name: block['name']?.toString() ?? '',
              );
            }
          case 'content_block_delta':
            final index = (event['index'] as num?)?.toInt() ?? 0;
            final delta = event['delta'] as Map<String, dynamic>?;
            if (delta == null) break;
            final deltaType = delta['type'] as String?;
            if (deltaType == 'text_delta') {
              final text = delta['text'] as String?;
              if (text != null && text.isNotEmpty) {
                yield TextDeltaEvent(text);
              }
            } else if (deltaType == 'thinking_delta') {
              final thinking = delta['thinking'] as String?;
              if (thinking != null && thinking.isNotEmpty) {
                yield ThinkingDeltaEvent(thinking);
              }
            } else if (deltaType == 'input_json_delta') {
              final partial = delta['partial_json'] as String?;
              if (partial != null) {
                activeToolCalls[index]?.jsonBuffer.write(partial);
              }
            }
          case 'content_block_stop':
            final index = (event['index'] as num?)?.toInt() ?? 0;
            final builder = activeToolCalls.remove(index);
            if (builder != null) {
              final args = builder.jsonBuffer.toString().trim();
              completedToolCalls.add(
                RequestedToolCall(
                  id: builder.id,
                  name: builder.name,
                  argumentsJson: args.isEmpty ? '{}' : args,
                ),
              );
            }
          case 'error':
            final err = event['error'] as Map<String, dynamic>?;
            yield StreamErrorEvent(
              err?['message']?.toString() ?? 'Anthropic stream error',
            );
            return;
        }
      }

      if (completedToolCalls.isNotEmpty) {
        yield ToolCallsEvent(completedToolCalls);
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

  Stream<ProviderStreamEvent> _parseNonStreaming(String raw) async* {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final content = decoded['content'] as List<dynamic>? ?? const [];
      final toolCalls = <RequestedToolCall>[];
      for (final rawBlock in content) {
        final block = rawBlock as Map<String, dynamic>;
        final type = block['type'] as String?;
        if (type == 'thinking') {
          final t = block['thinking'] as String?;
          if (t != null && t.isNotEmpty) yield ThinkingDeltaEvent(t);
        } else if (type == 'text') {
          final t = block['text'] as String?;
          if (t != null && t.isNotEmpty) yield TextDeltaEvent(t);
        } else if (type == 'tool_use') {
          toolCalls.add(
            RequestedToolCall(
              id: block['id']?.toString() ?? '',
              name: block['name']?.toString() ?? '',
              argumentsJson: jsonEncode(block['input'] ?? const {}),
            ),
          );
        }
      }
      if (toolCalls.isNotEmpty) yield ToolCallsEvent(toolCalls);
      yield const StreamDoneEvent();
    } catch (e) {
      yield StreamErrorEvent('Failed to parse Anthropic response: $e');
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
      throw Exception(_extractError(response.body, response.statusCode));
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final data = decoded['data'] as List<dynamic>? ?? const [];
    return data
        .map((e) => (e as Map<String, dynamic>)['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();
  }

  Map<String, String> _buildHeaders(AiPlatform platform) => {
        'Content-Type': 'application/json',
        'x-api-key': platform.apiKey.trim(),
        'anthropic-version': _anthropicVersion,
      };

  Map<String, dynamic> _buildRequestBody({
    required AiPlatform platform,
    required List<WireMessage> messages,
    required ThinkingEffort effectiveEffort,
    required List<ToolDefinition> tools,
  }) {
    final apiMessages = <Map<String, dynamic>>[];

    for (final msg in messages) {
      switch (msg) {
        case WireUserMessage():
          final blocks = <Map<String, dynamic>>[];
          for (final att in msg.attachments) {
            if (att.isImage) {
              blocks.add({
                'type': 'image',
                'source': {
                  'type': 'base64',
                  'media_type': att.mimeType,
                  'data': att.base64Data,
                },
              });
            } else {
              try {
                final text = utf8.decode(base64Decode(att.base64Data),
                    allowMalformed: true);
                blocks.add({
                  'type': 'text',
                  'text': '[Attachment: ${att.name}]\n$text',
                });
              } catch (_) {}
            }
          }
          if (msg.text.isNotEmpty || blocks.isEmpty) {
            blocks.add({'type': 'text', 'text': msg.text});
          }
          apiMessages.add({'role': 'user', 'content': blocks});
        case WireAssistantMessage():
          final blocks = <Map<String, dynamic>>[];
          if (msg.text.isNotEmpty) {
            blocks.add({'type': 'text', 'text': msg.text});
          }
          for (final tc in msg.toolCalls) {
            Map<String, dynamic> inputMap;
            try {
              inputMap = jsonDecode(tc.argumentsJson) as Map<String, dynamic>;
            } catch (_) {
              inputMap = const {};
            }
            blocks.add({
              'type': 'tool_use',
              'id': tc.id,
              'name': tc.name,
              'input': inputMap,
            });
          }
          apiMessages.add({'role': 'assistant', 'content': blocks});
        case WireToolResultMessage():
          // Merge consecutive tool results into a single user message per Anthropic spec.
          final resultBlock = {
            'type': 'tool_result',
            'tool_use_id': msg.toolCallId,
            'content': msg.output,
            if (msg.isError) 'is_error': true,
          };
          if (apiMessages.isNotEmpty &&
              apiMessages.last['role'] == 'user' &&
              apiMessages.last['content'] is List &&
              (apiMessages.last['content'] as List).isNotEmpty &&
              ((apiMessages.last['content'] as List).first as Map)['type'] ==
                  'tool_result') {
            (apiMessages.last['content'] as List).add(resultBlock);
          } else {
            apiMessages.add({
              'role': 'user',
              'content': [resultBlock],
            });
          }
      }
    }

    final budget = effectiveEffort.anthropicBudgetTokens;
    final maxTokens = platform.maxTokens ??
        (platform.reasoning ? (budget + 4096) : 4096);

    final body = <String, dynamic>{
      'model': platform.model.trim(),
      'max_tokens': maxTokens,
      'messages': apiMessages,
      'stream': platform.stream,
    };

    if (platform.systemPrompt.trim().isNotEmpty) {
      body['system'] = platform.systemPrompt.trim();
    }

    if (platform.reasoning) {
      body['thinking'] = {
        'type': 'enabled',
        'budget_tokens': budget < maxTokens ? budget : (maxTokens ~/ 2).clamp(1024, budget),
      };
    } else {
      if (platform.temperature != null) {
        body['temperature'] = platform.temperature;
      }
      if (platform.topP != null) {
        body['top_p'] = platform.topP;
      }
    }

    if (tools.isNotEmpty) {
      body['tools'] = tools
          .map(
            (t) => {
              'name': t.name,
              'description': t.description,
              'input_schema': t.parametersSchema,
            },
          )
          .toList();
    }

    return body;
  }

  String _extractError(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final err = decoded['error'];
      if (err is Map && err['message'] != null) {
        return 'HTTP $statusCode: ${err['message']}';
      }
    } catch (_) {}
    return 'HTTP $statusCode: ${body.length > 300 ? '${body.substring(0, 300)}…' : body}';
  }
}

class _AnthropicToolBuilder {
  _AnthropicToolBuilder({required this.id, required this.name});
  final String id;
  final String name;
  final StringBuffer jsonBuffer = StringBuffer();
}
