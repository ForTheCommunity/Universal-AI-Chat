import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

/// Markdown renderer backed by `flutter_markdown_plus` + `package:markdown`
/// with GitHub Flavored Markdown (tables, task lists, nested lists, blockquotes)
/// and custom copyable fenced code blocks.
class MarkdownView extends StatelessWidget {
  const MarkdownView({
    super.key,
    required this.data,
    this.textStyle,
  });

  final String data;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final baseStyle = textStyle ??
        theme.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurface,
          height: 1.52,
        ) ??
        TextStyle(fontSize: 14.5, height: 1.52, color: scheme.onSurface);

    final styleSheet = MarkdownStyleSheet(
      p: baseStyle,
      h1: baseStyle.copyWith(
        fontSize: (baseStyle.fontSize ?? 14.5) + 7,
        fontWeight: FontWeight.w800,
        height: 1.35,
      ),
      h2: baseStyle.copyWith(
        fontSize: (baseStyle.fontSize ?? 14.5) + 4.5,
        fontWeight: FontWeight.w700,
        height: 1.35,
      ),
      h3: baseStyle.copyWith(
        fontSize: (baseStyle.fontSize ?? 14.5) + 2.5,
        fontWeight: FontWeight.w700,
        height: 1.35,
      ),
      h4: baseStyle.copyWith(
        fontSize: (baseStyle.fontSize ?? 14.5) + 1.5,
        fontWeight: FontWeight.w700,
      ),
      h5: baseStyle.copyWith(fontWeight: FontWeight.w700),
      h6: baseStyle.copyWith(
        fontWeight: FontWeight.w700,
        color: scheme.onSurfaceVariant,
      ),
      em: baseStyle.copyWith(fontStyle: FontStyle.italic),
      strong: baseStyle.copyWith(fontWeight: FontWeight.w700),
      del: baseStyle.copyWith(decoration: TextDecoration.lineThrough),
      listBullet: baseStyle.copyWith(
        color: scheme.primary,
        fontWeight: FontWeight.w600,
      ),
      checkbox: baseStyle.copyWith(color: scheme.primary),
      code: baseStyle.copyWith(
        fontFamily: 'monospace',
        fontSize: (baseStyle.fontSize ?? 14.5) - 1,
        color: scheme.primary,
        backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.75),
      ),
      codeblockPadding: EdgeInsets.zero,
      codeblockDecoration: const BoxDecoration(color: Colors.transparent),
      blockquote: baseStyle.copyWith(
        color: scheme.onSurfaceVariant,
        fontStyle: FontStyle.italic,
      ),
      blockquoteDecoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        border: Border(left: BorderSide(color: scheme.primary, width: 3)),
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
      ),
      blockquotePadding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      a: baseStyle.copyWith(
        color: scheme.primary,
        decoration: TextDecoration.underline,
      ),
      tableHead: baseStyle.copyWith(fontWeight: FontWeight.w700),
      tableBody: baseStyle,
      tableBorder: TableBorder.all(
        color: scheme.outlineVariant,
        borderRadius: BorderRadius.circular(8),
      ),
      tableCellsPadding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.8)),
        ),
      ),
    );

    return MarkdownBody(
      data: data,
      selectable: true,
      extensionSet: md.ExtensionSet.gitHubWeb,
      styleSheet: styleSheet,
      builders: {
        'pre': _FencedCodeBlockBuilder(),
      },
      onTapLink: (text, href, title) {
        if (href == null || href.isEmpty) return;
        Clipboard.setData(ClipboardData(text: href));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Link copied: $href'),
            duration: const Duration(seconds: 2),
          ),
        );
      },
    );
  }
}

class _FencedCodeBlockBuilder extends MarkdownElementBuilder {
  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    var language = '';
    var codeText = element.textContent;

    final children = element.children;
    if (children != null && children.isNotEmpty) {
      final first = children.first;
      if (first is md.Element && first.tag == 'code') {
        codeText = first.textContent;
        final cls = first.attributes['class'] ?? '';
        if (cls.startsWith('language-')) {
          language = cls.substring('language-'.length).trim();
        }
      }
    }

    if (codeText.endsWith('\n')) {
      codeText = codeText.substring(0, codeText.length - 1);
    }

    return _CodeBlockWidget(language: language, code: codeText);
  }
}

class _CodeBlockWidget extends StatefulWidget {
  const _CodeBlockWidget({required this.language, required this.code});

  final String language;
  final String code;

  @override
  State<_CodeBlockWidget> createState() => _CodeBlockWidgetState();
}

class _CodeBlockWidgetState extends State<_CodeBlockWidget> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0E1117) : const Color(0xFFF3F5F9);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(11),
              ),
            ),
            child: Row(
              children: [
                Text(
                  widget.language.isEmpty ? 'code' : widget.language,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const Spacer(),
                InkWell(
                  onTap: _copy,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _copied ? Icons.check : Icons.copy_rounded,
                          size: 14,
                          color: _copied
                              ? Colors.green
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _copied ? 'Copied' : 'Copy',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              widget.code,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                height: 1.45,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
