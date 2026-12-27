import 'package:intl/intl.dart';

import '../models/ai_platform.dart';
import '../models/chat_models.dart';

/// Exports a chat conversation as clean Markdown.
/// Credentials and API keys are never included.
class MarkdownExporter {
  static String exportChat(
    ChatRoom room,
    Map<String, AiPlatform> platformsByUid, {
    bool includeThoughts = true,
    bool includeToolTraces = true,
  }) {
    final buf = StringBuffer();
    final fmt = DateFormat('yyyy-MM-dd HH:mm');

    buf.writeln('# ${room.title}');
    buf.writeln();
    buf.writeln('- Created: ${fmt.format(room.createdAt)}');
    buf.writeln('- Updated: ${fmt.format(room.updatedAt)}');
    final names = room.platformUids
        .map((uid) => platformsByUid[uid]?.name ?? 'Platform')
        .join(', ');
    if (names.isNotEmpty) {
      buf.writeln('- Platforms: $names');
    }
    buf.writeln();
    buf.writeln('---');
    buf.writeln();

    for (final msg in room.messages) {
      if (msg.isUser) {
        buf.writeln('## User (${fmt.format(msg.createdAt)})');
        buf.writeln();
        if (msg.attachments.isNotEmpty) {
          final attList =
              msg.attachments.map((a) => '`${a.name}` (${a.formattedSize})').join(', ');
          buf.writeln('_Attachments: ${attList}_');
          buf.writeln();
        }
        buf.writeln(msg.content);
        buf.writeln();
      } else {
        final platform = platformsByUid[msg.platformUid];
        final label = msg.platformNameSnapshot ?? platform?.name ?? 'Assistant';
        final model = msg.modelSnapshot ?? platform?.model ?? '';
        buf.writeln(
          '### $label${model.isNotEmpty ? ' (`$model`)' : ''} — ${fmt.format(msg.createdAt)}',
        );
        buf.writeln();

        final thoughts = msg.effectiveThoughts;
        if (includeThoughts && thoughts.trim().isNotEmpty) {
          buf.writeln('<details><summary>Thinking</summary>');
          buf.writeln();
          buf.writeln(thoughts.trim());
          buf.writeln();
          buf.writeln('</details>');
          buf.writeln();
        }

        final traces = msg.effectiveToolTraces;
        if (includeToolTraces && traces.isNotEmpty) {
          buf.writeln('<details><summary>Tool Calls (${traces.length})</summary>');
          buf.writeln();
          for (final trace in traces) {
            buf.writeln(
              '- **${trace.toolName}** (${trace.sourceLabel}, ${trace.status.name}, ${trace.durationMs}ms)',
            );
            if (trace.argumentsJson.isNotEmpty) {
              buf.writeln('  - Args: `${_truncate(trace.argumentsJson, 400)}`');
            }
            if (trace.output.isNotEmpty) {
              buf.writeln('  - Output: `${_truncate(trace.output, 800)}`');
            }
          }
          buf.writeln();
          buf.writeln('</details>');
          buf.writeln();
        }

        final error = msg.effectiveError;
        if (error != null && error.isNotEmpty) {
          buf.writeln('> **Error:** $error');
          buf.writeln();
        }

        if (msg.effectiveContent.isNotEmpty) {
          buf.writeln(msg.effectiveContent);
          buf.writeln();
        }
      }
    }

    return buf.toString().trimRight();
  }

  static String _truncate(String text, int maxChars) {
    final singleLine = text.replaceAll('\n', ' ').trim();
    if (singleLine.length <= maxChars) return singleLine;
    return '${singleLine.substring(0, maxChars)}…';
  }
}
