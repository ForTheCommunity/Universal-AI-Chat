import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/ai_platform.dart';
import '../../models/chat_attachment.dart';
import '../../models/chat_models.dart';
import '../../models/provider_type.dart';
import '../../services/file_picker_service.dart';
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
    final attachments = message.effectiveAttachments;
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
            else if (isStreaming && attachments.isEmpty)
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

            // AI-generated images / files with one-tap Save via file_picker
            if (attachments.isNotEmpty) ...[
              if (content.isNotEmpty) const SizedBox(height: 12),
              _GeneratedAttachmentsGallery(attachments: attachments),
            ],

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

class _GeneratedAttachmentsGallery extends StatelessWidget {
  const _GeneratedAttachmentsGallery({required this.attachments});

  final List<ChatAttachment> attachments;

  Future<void> _save(BuildContext context, ChatAttachment att) async {
    try {
      final saved = await FilePickerService().saveAttachmentFile(att);
      if (!context.mounted || saved == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved to $saved')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save ${att.name}: $e')),
      );
    }
  }

  void _openImagePreview(BuildContext context, ChatAttachment att) {
    final bytes = base64Decode(att.base64Data);
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${att.name} (${att.formattedSize})',
                      style: Theme.of(ctx).textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _save(ctx, att),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Save'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                maxScale: 5,
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  IconData _iconForMime(String mime) {
    final lower = mime.toLowerCase();
    if (lower.startsWith('audio/')) return Icons.audio_file_outlined;
    if (lower.startsWith('video/')) return Icons.video_file_outlined;
    if (lower.contains('pdf')) return Icons.picture_as_pdf_outlined;
    return Icons.insert_drive_file_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final att in attachments)
          if (att.isImage)
            Stack(
              children: [
                GestureDetector(
                  onTap: () => _openImagePreview(context, att),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 340,
                        maxHeight: 340,
                      ),
                      child: Image.memory(
                        base64Decode(att.base64Data),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          padding: const EdgeInsets.all(12),
                          color: scheme.surfaceContainerHighest,
                          child: Text('Could not render ${att.name}'),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 30),
                    ),
                    onPressed: () => _save(context, att),
                    icon: const Icon(Icons.download_rounded, size: 15),
                    label: const Text('Save', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_iconForMime(att.mimeType), color: scheme.primary),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          att.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        Text(
                          '${att.mimeType} • ${att.formattedSize}',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 30),
                    ),
                    onPressed: () => _save(context, att),
                    icon: const Icon(Icons.download_rounded, size: 15),
                    label: const Text('Save', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
      ],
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
