import 'dart:convert';

import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../models/ai_platform.dart';
import '../../models/chat_attachment.dart';
import '../../models/provider_type.dart';
import '../providers/provider_client.dart';

/// Built-in zero-config on-device tools (`current_datetime`, `read_url`, `web_search`).
class BuiltInTools {
  static const int maxOutputChars = 64 * 1024;
  static const int maxDownloadBytes = 1024 * 1024;

  static const ToolDefinition currentDateTimeDef = ToolDefinition(
    name: 'current_datetime',
    description:
        'Returns the current local and UTC date, time, day of week, and timezone.',
    parametersSchema: {
      'type': 'object',
      'properties': <String, dynamic>{},
    },
    sourceLabel: 'Built-in',
  );

  static const ToolDefinition readUrlDef = ToolDefinition(
    name: 'read_url',
    description:
        'Fetches a public HTTP(S) web page and extracts readable plain text.',
    parametersSchema: {
      'type': 'object',
      'properties': {
        'url': {
          'type': 'string',
          'description': 'The public HTTP or HTTPS URL to read.',
        },
      },
      'required': ['url'],
    },
    sourceLabel: 'Built-in',
  );

  static const ToolDefinition webSearchDef = ToolDefinition(
    name: 'web_search',
    description:
        'Searches the public web via DuckDuckGo Lite and returns top titles, URLs, and snippets. Use read_url on a returned URL if you need full page details.',
    parametersSchema: {
      'type': 'object',
      'properties': {
        'query': {
          'type': 'string',
          'description': 'The search query.',
        },
        'max_results': {
          'type': 'integer',
          'description': 'Maximum number of results to return (1-10, default 6).',
        },
      },
      'required': ['query'],
    },
    sourceLabel: 'Built-in',
  );

  static const ToolDefinition generateImageDef = ToolDefinition(
    name: 'generate_image',
    description:
        'Generates an image from a detailed text prompt and displays it directly in the chat. Use this whenever the user asks you to create, draw, or generate an image or picture.',
    parametersSchema: {
      'type': 'object',
      'properties': {
        'prompt': {
          'type': 'string',
          'description':
              'Detailed visual description of the image to generate.',
        },
      },
      'required': ['prompt'],
    },
    sourceLabel: 'Built-in',
  );

  static String runCurrentDateTime() {
    final now = DateTime.now();
    final utc = now.toUtc();
    return jsonEncode({
      'local_iso': now.toIso8601String(),
      'utc_iso': utc.toIso8601String(),
      'formatted': DateFormat('EEEE, MMMM d, y HH:mm:ss').format(now),
      'timezone': now.timeZoneName,
      'utc_offset_hours': now.timeZoneOffset.inMinutes / 60.0,
    });
  }

  /// Zero-config web search using DuckDuckGo Lite HTML5 DOM parsing.
  static Future<String> runWebSearch(
    String query, {
    int maxResults = 6,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      throw Exception('Search query cannot be empty.');
    }
    final limit = maxResults.clamp(1, 10);

    final response = await http
        .post(
          Uri.parse('https://lite.duckduckgo.com/lite/'),
          headers: const {
            'Content-Type': 'application/x-www-form-urlencoded',
            'User-Agent':
                'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
            'Accept': 'text/html,application/xhtml+xml',
            'Accept-Language': 'en-US,en;q=0.9',
          },
          body: {'q': trimmed},
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 202 || response.statusCode == 429) {
      return jsonEncode({
        'query': trimmed,
        'results': const [],
        'note':
            'DuckDuckGo Lite temporarily rate-limited this request. Answer from existing knowledge or ask the user for a direct URL.',
      });
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Web search failed with HTTP ${response.statusCode}.');
    }

    final results = parseDuckDuckGoLiteHtml(response.body, limit: limit);
    return _capOutput(
      jsonEncode({
        'query': trimmed,
        'results': results,
        if (results.isEmpty)
          'note':
              'No search results were returned (the query may have no matches or search may be temporarily throttled).',
      }),
    );
  }

  /// Parses DuckDuckGo Lite HTML into structured `{title, url, snippet}` maps.
  static List<Map<String, String>> parseDuckDuckGoLiteHtml(
    String html, {
    int limit = 6,
  }) {
    final doc = html_parser.parse(html);
    final linkElements = doc.querySelectorAll('a.result-link');
    final snippetElements = doc.querySelectorAll('td.result-snippet');

    final results = <Map<String, String>>[];
    for (var i = 0; i < linkElements.length && results.length < limit; i++) {
      final linkEl = linkElements[i];
      final title = linkEl.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final rawHref = linkEl.attributes['href']?.trim() ?? '';
      final url = _unwrapDuckDuckGoUrl(rawHref);
      if (title.isEmpty || url.isEmpty) continue;

      final snippet = i < snippetElements.length
          ? snippetElements[i].text.replaceAll(RegExp(r'\s+'), ' ').trim()
          : '';

      results.add({
        'title': title,
        'url': url,
        if (snippet.isNotEmpty) 'snippet': snippet,
      });
    }
    return results;
  }

  /// Hardened URL reader: blocks private, loopback, link-local, and metadata hosts.
  static Future<String> runReadUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw Exception('Only valid http:// and https:// URLs are allowed.');
    }
    if (_isBlockedHost(uri.host)) {
      throw Exception(
        'Access to private, loopback, or metadata host "${uri.host}" is blocked.',
      );
    }

    final client = http.Client();
    try {
      final request = http.Request('GET', uri)
        ..headers['User-Agent'] = 'UniversalAIChat/1.0 (ReadUrlTool)'
        ..headers['Accept'] = 'text/html, text/plain, application/json;q=0.9';
      final response = await client.send(request).timeout(
            const Duration(seconds: 25),
          );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode} when fetching $uri');
      }

      final bytes = <int>[];
      await for (final chunk in response.stream) {
        bytes.addAll(chunk);
        if (bytes.length >= maxDownloadBytes) break;
      }

      final rawText = utf8.decode(bytes, allowMalformed: true);
      final contentType = response.headers['content-type'] ?? '';
      final extracted = contentType.contains('html')
          ? extractReadableTextFromHtml(rawText)
          : rawText.trim();

      return _capOutput(extracted);
    } finally {
      client.close();
    }
  }

  /// Generates an image using the active platform's provider API (Gemini or OpenAI)
  /// so users never have to manually switch models just to generate an image.
  static Future<({String summary, ChatAttachment attachment})> runGenerateImage({
    required AiPlatform platform,
    required String prompt,
  }) async {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) {
      throw Exception('Image prompt cannot be empty.');
    }

    if (platform.providerType == ProviderType.gemini) {
      final baseUrl = normalizeBaseUrl(
        platform.apiUrl,
        platform.providerType.defaultBaseUrl,
      );
      final uri = Uri.parse(
        '$baseUrl/models/gemini-2.5-flash-image:generateContent?key=${Uri.encodeQueryComponent(platform.apiKey.trim())}',
      );
      final res = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {'text': trimmed},
                  ],
                },
              ],
              'generationConfig': {
                'responseModalities': ['TEXT', 'IMAGE'],
              },
            }),
          )
          .timeout(const Duration(seconds: 60));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
          'Gemini image generation failed (HTTP ${res.statusCode}): ${res.body}',
        );
      }

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = decoded['candidates'] as List<dynamic>? ?? const [];
      for (final cand in candidates) {
        final content =
            (cand as Map<String, dynamic>)['content'] as Map<String, dynamic>?;
        final parts = content?['parts'] as List<dynamic>? ?? const [];
        for (final rawPart in parts) {
          final part = rawPart as Map<String, dynamic>;
          final inline = (part['inlineData'] ?? part['inline_data'])
              as Map<String, dynamic>?;
          if (inline == null) continue;
          final data = inline['data']?.toString() ?? '';
          if (data.isEmpty) continue;
          final mime = (inline['mimeType'] ?? inline['mime_type'])?.toString() ??
              'image/png';
          final ext = mime.contains('jpeg') || mime.contains('jpg')
              ? 'jpg'
              : mime.contains('webp')
                  ? 'webp'
                  : 'png';
          final ts = DateTime.now().microsecondsSinceEpoch;
          return (
            summary: 'Image generated and displayed to the user.',
            attachment: ChatAttachment(
              id: 'gen_img_$ts',
              name: 'generated_image.$ext',
              mimeType: mime,
              base64Data: data,
              sizeBytes: (data.length * 3) ~/ 4,
            ),
          );
        }
      }
      throw Exception('Gemini did not return an image in the response.');
    }

    if (platform.providerType == ProviderType.openai) {
      final baseUrl = normalizeBaseUrl(
        platform.apiUrl,
        platform.providerType.defaultBaseUrl,
      );
      final uri = Uri.parse('$baseUrl/images/generations');
      final res = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              if (platform.apiKey.trim().isNotEmpty)
                'Authorization': 'Bearer ${platform.apiKey.trim()}',
            },
            body: jsonEncode({
              'model': 'gpt-image-1',
              'prompt': trimmed,
              'size': '1024x1024',
            }),
          )
          .timeout(const Duration(seconds: 60));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
          'OpenAI image generation failed (HTTP ${res.statusCode}): ${res.body}',
        );
      }

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final dataList = decoded['data'] as List<dynamic>? ?? const [];
      if (dataList.isNotEmpty) {
        final item = dataList.first as Map<String, dynamic>;
        final b64 = item['b64_json']?.toString() ?? '';
        if (b64.isNotEmpty) {
          final ts = DateTime.now().microsecondsSinceEpoch;
          return (
            summary: 'Image generated and displayed to the user.',
            attachment: ChatAttachment(
              id: 'gen_img_$ts',
              name: 'generated_image.png',
              mimeType: 'image/png',
              base64Data: b64,
              sizeBytes: (b64.length * 3) ~/ 4,
            ),
          );
        }
      }
      throw Exception('OpenAI did not return base64 image data.');
    }

    throw Exception(
      'Image generation is not supported for ${platform.providerType.displayName}.',
    );
  }

  /// Extracts clean readable text from HTML using `package:html` DOM parsing.
  static String extractReadableTextFromHtml(String html) {
    final doc = html_parser.parse(html);
    for (final el in doc.querySelectorAll('script, style, noscript, svg, iframe')) {
      el.remove();
    }
    final title = doc.querySelector('title')?.text.trim() ?? '';
    final bodyText = (doc.body?.text ?? doc.documentElement?.text ?? '')
        .replaceAll('\r\n', '\n')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r' *\n *'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();

    if (title.isNotEmpty && bodyText.isNotEmpty && !bodyText.startsWith(title)) {
      return '$title\n\n$bodyText';
    }
    if (bodyText.isNotEmpty) return bodyText;
    return '(No readable text extracted from page)';
  }

  static String _unwrapDuckDuckGoUrl(String href) {
    if (href.isEmpty) return '';
    final normalized = href.startsWith('//') ? 'https:$href' : href;
    final parsed = Uri.tryParse(normalized);
    if (parsed == null) return normalized;
    final uddg = parsed.queryParameters['uddg'];
    if (uddg != null && uddg.isNotEmpty) {
      return uddg;
    }
    return normalized;
  }

  static bool _isBlockedHost(String host) {
    final lower = host.trim().toLowerCase();
    if (lower.isEmpty ||
        lower == 'localhost' ||
        lower == '0.0.0.0' ||
        lower == '::1' ||
        lower.endsWith('.local') ||
        lower.endsWith('.internal')) {
      return true;
    }
    final ipv4 = RegExp(r'^(\d+)\.(\d+)\.(\d+)\.(\d+)$').firstMatch(lower);
    if (ipv4 != null) {
      final a = int.parse(ipv4.group(1)!);
      final b = int.parse(ipv4.group(2)!);
      if (a == 127 || a == 10 || a == 0) return true;
      if (a == 169 && b == 254) return true;
      if (a == 192 && b == 168) return true;
      if (a == 172 && b >= 16 && b <= 31) return true;
    }
    return false;
  }

  static String _capOutput(String input) {
    if (input.length <= maxOutputChars) return input;
    return '${input.substring(0, maxOutputChars)}\n...[output truncated at 64 KiB]';
  }
}
