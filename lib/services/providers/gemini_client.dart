import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/ai_platform.dart';
import '../../models/chat_attachment.dart';
import '../../models/thinking_effort.dart';
import 'provider_client.dart';

/// Handles Google Gemini REST API (`streamGenerateContent?alt=sse`) with
/// thinking parts, multimodal attachments, and native function calling.
class GeminiClient implements ProviderClient {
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
      final modelName = platform.model.trim().startsWith('models/')
          ? platform.model.trim().substring('models/'.length)
          : platform.model.trim();
      final action = platform.stream
          ? 'streamGenerateContent?alt=sse&key=${Uri.encodeQueryComponent(platform.apiKey.trim())}'
          : 'generateContent?key=${Uri.encodeQueryComponent(platform.apiKey.trim())}';
      final uri = Uri.parse('$baseUrl/models/$modelName:$action');

      final body = _buildRequestBody(
        platform: platform,
        messages: messages,
        effectiveEffort: effectiveEffort,
        tools: tools,
      );

      final request = http.Request('POST', uri)
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(body);

      final response = await client
          .send(request)
          .timeout(Duration(seconds: platform.timeoutSeconds.clamp(10, 300)));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errBody = await response.stream.bytesToString();
        final parsed = _extractError(errBody, response.statusCode);
        final toolUnsupported = tools.isNotEmpty &&
            (parsed.toLowerCase().contains('function') ||
                parsed.toLowerCase().contains('tool') ||
                response.statusCode == 400);
        yield StreamErrorEvent(parsed, isToolUnsupported: toolUnsupported);
        return;
      }

      if (!platform.stream) {
        final raw = await response.stream.bytesToString();
        yield* _parseChunkJson(raw);
        yield const StreamDoneEvent();
        return;
      }

      final toolCalls = <RequestedToolCall>[];
      final lines = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      await for (final line in lines) {
        if (cancellationToken?.isCancelled ?? false) return;
        final trimmed = line.trim();
        if (!trimmed.startsWith('data:')) continue;
        final data = trimmed.substring(5).trim();
        if (data.isEmpty) continue;

        await for (final event in _parseChunkJson(data)) {
          if (event is ToolCallsEvent) {
            toolCalls.addAll(event.toolCalls);
          } else {
            yield event;
          }
        }
      }

      if (toolCalls.isNotEmpty) {
        yield ToolCallsEvent(toolCalls);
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

  Stream<ProviderStreamEvent> _parseChunkJson(String raw) async* {
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    if (decoded['error'] != null) {
      final err = decoded['error'];
      final msg = err is Map ? (err['message'] ?? err.toString()) : '$err';
      yield StreamErrorEvent('$msg');
      return;
    }

    final candidates = decoded['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) return;

    final content =
        (candidates.first as Map<String, dynamic>)['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null) return;

    final foundTools = <RequestedToolCall>[];
    for (var i = 0; i < parts.length; i++) {
      final part = parts[i] as Map<String, dynamic>;
      final isThought = part['thought'] == true;
      final text = part['text'] as String?;
      if (text != null && text.isNotEmpty) {
        yield isThought ? ThinkingDeltaEvent(text) : TextDeltaEvent(text);
      }

      final inlineData =
          (part['inlineData'] ?? part['inline_data']) as Map<String, dynamic>?;
      if (inlineData != null) {
        final data = inlineData['data']?.toString() ?? '';
        final mimeType =
            (inlineData['mimeType'] ?? inlineData['mime_type'])?.toString() ??
                'image/png';
        if (data.isNotEmpty) {
          final ext = _extensionForMime(mimeType);
          final ts = DateTime.now().microsecondsSinceEpoch;
          final approxBytes = (data.length * 3) ~/ 4;
          yield GeneratedAttachmentEvent(
            ChatAttachment(
              id: 'gemini_att_${ts}_$i',
              name: 'generated_${i + 1}.$ext',
              mimeType: mimeType,
              base64Data: data,
              sizeBytes: approxBytes,
            ),
          );
        }
      }

      final fnCall = part['functionCall'] as Map<String, dynamic>?;
      if (fnCall != null) {
        final signature =
            (part['thoughtSignature'] ?? part['thought_signature'])?.toString();
        foundTools.add(
          RequestedToolCall(
            id: 'gemini_call_${DateTime.now().microsecondsSinceEpoch}_$i',
            name: fnCall['name']?.toString() ?? '',
            argumentsJson: jsonEncode(fnCall['args'] ?? const {}),
            thoughtSignature: signature,
          ),
        );
      }
    }

    if (foundTools.isNotEmpty) {
      yield ToolCallsEvent(foundTools);
    }
  }

  @override
  Future<List<String>> fetchModels(AiPlatform platform) async {
    final baseUrl = normalizeBaseUrl(
      platform.apiUrl,
      platform.providerType.defaultBaseUrl,
    );
    final uri = Uri.parse(
      '$baseUrl/models?key=${Uri.encodeQueryComponent(platform.apiKey.trim())}',
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_extractError(response.body, response.statusCode));
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final models = decoded['models'] as List<dynamic>? ?? const [];
    final results = <String>[];
    for (final raw in models) {
      final m = raw as Map<String, dynamic>;
      final methods = (m['supportedGenerationMethods'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [];
      if (!methods.contains('generateContent')) continue;
      final name = (m['name'] as String?) ?? '';
      if (name.isEmpty) continue;
      results.add(name.startsWith('models/') ? name.substring(7) : name);
    }
    results.sort();
    return results;
  }

  Map<String, dynamic> _buildRequestBody({
    required AiPlatform platform,
    required List<WireMessage> messages,
    required ThinkingEffort effectiveEffort,
    required List<ToolDefinition> tools,
  }) {
    final contents = <Map<String, dynamic>>[];

    for (final msg in messages) {
      switch (msg) {
        case WireUserMessage():
          final parts = <Map<String, dynamic>>[];
          if (msg.text.isNotEmpty) {
            parts.add({'text': msg.text});
          }
          for (final att in msg.attachments) {
            if (att.isImage) {
              parts.add({
                'inlineData': {
                  'mimeType': att.mimeType,
                  'data': att.base64Data,
                },
              });
            } else {
              try {
                final text = utf8.decode(base64Decode(att.base64Data),
                    allowMalformed: true);
                parts.add({'text': '[Attachment: ${att.name}]\n$text'});
              } catch (_) {}
            }
          }
          if (parts.isEmpty) parts.add({'text': ''});
          contents.add({'role': 'user', 'parts': parts});
        case WireAssistantMessage():
          final parts = <Map<String, dynamic>>[];
          if (msg.text.isNotEmpty) {
            parts.add({'text': msg.text});
          }
          for (final tc in msg.toolCalls) {
            Map<String, dynamic> args;
            try {
              args = jsonDecode(tc.argumentsJson) as Map<String, dynamic>;
            } catch (_) {
              args = const {};
            }
            parts.add({
              'functionCall': {
                'name': tc.name,
                'args': args,
              },
              if (tc.thoughtSignature != null &&
                  tc.thoughtSignature!.isNotEmpty)
                'thoughtSignature': tc.thoughtSignature,
            });
          }
          if (parts.isNotEmpty) {
            contents.add({'role': 'model', 'parts': parts});
          }
        case WireToolResultMessage():
          final fnPart = {
            'functionResponse': {
              'name': msg.toolName,
              'response': {'result': msg.output},
            },
          };
          if (contents.isNotEmpty &&
              contents.last['role'] == 'user' &&
              (contents.last['parts'] as List).isNotEmpty &&
              ((contents.last['parts'] as List).first as Map)
                  .containsKey('functionResponse')) {
            (contents.last['parts'] as List).add(fnPart);
          } else {
            contents.add({
              'role': 'user',
              'parts': [fnPart],
            });
          }
      }
    }

    final isImageGenModel = platform.model.trim().toLowerCase().contains('image');

    final generationConfig = <String, dynamic>{};
    if (platform.temperature != null) {
      generationConfig['temperature'] = platform.temperature;
    }
    if (platform.topP != null) {
      generationConfig['topP'] = platform.topP;
    }
    if (platform.maxTokens != null) {
      generationConfig['maxOutputTokens'] = platform.maxTokens;
    }
    if (isImageGenModel) {
      generationConfig['responseModalities'] = const ['TEXT', 'IMAGE'];
    } else if (platform.reasoning) {
      generationConfig['thinkingConfig'] = {
        'includeThoughts': true,
      };
    }

    final body = <String, dynamic>{
      'contents': contents,
      if (generationConfig.isNotEmpty) 'generationConfig': generationConfig,
    };

    if (platform.systemPrompt.trim().isNotEmpty && !isImageGenModel) {
      body['systemInstruction'] = {
        'parts': [
          {'text': platform.systemPrompt.trim()},
        ],
      };
    }

    if (tools.isNotEmpty && !isImageGenModel) {
      body['tools'] = [
        {
          'functionDeclarations': tools
              .map(
                (t) => {
                  'name': t.name,
                  'description': t.description,
                  'parameters': _sanitizeSchemaForGemini(t.parametersSchema),
                },
              )
              .toList(),
        },
      ];
    }

    return body;
  }

  /// Strips JSON Schema keys Gemini's OpenAPI subset rejects (like `$schema` or `additionalProperties`).
  Map<String, dynamic> _sanitizeSchemaForGemini(Map<String, dynamic> schema) {
    final cleaned = <String, dynamic>{};
    for (final entry in schema.entries) {
      if (entry.key == r'$schema' || entry.key == 'additionalProperties') {
        continue;
      }
      if (entry.value is Map<String, dynamic>) {
        cleaned[entry.key] =
            _sanitizeSchemaForGemini(entry.value as Map<String, dynamic>);
      } else {
        cleaned[entry.key] = entry.value;
      }
    }
    return cleaned;
  }

  String _extensionForMime(String mimeType) {
    final lower = mimeType.toLowerCase().split(';').first.trim();
    return switch (lower) {
      'image/png' => 'png',
      'image/jpeg' || 'image/jpg' => 'jpg',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      'audio/mpeg' || 'audio/mp3' => 'mp3',
      'audio/wav' => 'wav',
      'audio/ogg' => 'ogg',
      'video/mp4' => 'mp4',
      'video/webm' => 'webm',
      'application/pdf' => 'pdf',
      'application/json' => 'json',
      'text/plain' => 'txt',
      'text/markdown' => 'md',
      _ => 'bin',
    };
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
