import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/ai_platform.dart';
import '../../models/chat_models.dart';
import '../../models/provider_type.dart';
import 'markdown_view.dart';
import 'platform_avatar.dart';
import 'thinking_block.dart';

class UserMessageBubble extends StatelessWidget {
  const UserMessageBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.attachments.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final att in message.attachments)
                      if (att.isImage)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.memory(
                            base64Decode(att.base64Data),
                            width: 110,
                            height: 110,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Chip(
                              avatar: const Icon(Icons.image, size: 16),
                              label: Text(att.name),
                            ),
                          ),
                        )
                      else
                        Chip(
                          avatar: const Icon(Icons.attach_file, size: 16),
                          label: Text('${att.name} (${att.formattedSize})'),
                        ),
                  ],
                ),
                if (message.content.isNotEmpty) const SizedBox(height: 8),
              ],
              if (message.content.isNotEmpty)
                SelectableText(
                  message.content,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                        height: 1.48,
                      ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AssistantMessageCard extends StatelessWidget {
  const AssistantMessageCard({
    super.key,
    required this.message,
    required this.platform,
    required this.isStreaming,
    required this.onRegenerate,
    required this.onStop,
    required this.onSelectRevision,
  });

  final ChatMessage message;
  final AiPlatform? platform;
  final bool isStreaming;
  final VoidCallback onRegenerate;
  final VoidCallback onStop;
  final ValueChanged<int> onSelectRevision;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final providerType = platform?.providerType ?? ProviderType.custom;
    final title = message.platformNameSnapshot ?? platform?.name ?? 'Assistant';
    final model = message.modelSnapshot ?? platform?.model ?? '';
    final content = message.effectiveContent;
    final thoughts = message.effectiveThoughts;
    final error = message.effectiveError;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row
            Row(
              children: [
                PlatformAvatar(providerType: providerType, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (model.isNotEmpty)
                        Text(
                          model,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontFamily: 'monospace',
                                  ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (isStreaming)
                  FilledButton.tonalIcon(
                    onPressed: onStop,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 30),
                    ),
                    icon: const Icon(Icons.stop_rounded, size: 16),
                    label: const Text('Stop', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Thinking block
            if (thoughts.isNotEmpty)
              ThinkingBlock(
                thoughts: thoughts,
                isStreaming: isStreaming && content.isEmpty,
              ),

            // Main response body
            if (content.isNotEmpty)
              MarkdownView(data: content)
            else if (isStreaming)
              Row(
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Generating response…',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),

            // Error banner
            if (error != null && error.isNotEmpty) ...[
              if (content.isNotEmpty) const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 18,
                      color: scheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SelectableText(
                        error,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onErrorContainer,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Footer actions
            if (!isStreaming) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  if (message.totalRevisions > 1) ...[
                    _RevisionStepper(
                      current: message.displayedRevisionNumber,
                      total: message.totalRevisions,
                      onPrevious: message.displayedRevisionNumber > 1
                          ? () => onSelectRevision(
                                message.displayedRevisionNumber - 2,
                              )
                          : null,
                      onNext: message.displayedRevisionNumber <
                              message.totalRevisions
                          ? () {
                              final nextOneBased =
                                  message.displayedRevisionNumber + 1;
                              onSelectRevision(
                                nextOneBased == message.totalRevisions
                                    ? -1
                                    : nextOneBased - 1,
                              );
                            }
                          : null,
                    ),
                    const SizedBox(width: 8),
                  ],
                  IconButton(
                    tooltip: 'Copy response',
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    onPressed: content.isEmpty
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(text: content));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Copied to clipboard'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                    icon: const Icon(Icons.copy_rounded),
                  ),
                  IconButton(
                    tooltip: 'Regenerate',
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    onPressed: platform != null ? onRegenerate : null,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RevisionStepper extends StatelessWidget {
  const _RevisionStepper({
    required this.current,
    required this.total,
    required this.onPrevious,
    required this.onNext,
  });

  final int current;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left, size: 18),
          visualDensity: VisualDensity.compact,
          onPressed: onPrevious,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
        ),
        Text(
          '$current / $total',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right, size: 18),
          visualDensity: VisualDensity.compact,
          onPressed: onNext,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
        ),
      ],
    );
  }
}
