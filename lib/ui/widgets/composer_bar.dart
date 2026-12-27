import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/chat_attachment.dart';
import '../../models/thinking_effort.dart';
import '../../services/file_picker_service.dart';

class ComposerBar extends StatefulWidget {
  const ComposerBar({
    super.key,
    required this.isStreaming,
    required this.hasPlatforms,
    required this.enterToSend,
    required this.thinkingEffortOverride,
    required this.onSend,
    required this.onStopAll,
    required this.onThinkingEffortChanged,
    required this.onOpenPlatforms,
  });

  final bool isStreaming;
  final bool hasPlatforms;
  final bool enterToSend;
  final ThinkingEffort? thinkingEffortOverride;
  final Future<void> Function(String text, List<ChatAttachment> attachments)
      onSend;
  final VoidCallback onStopAll;
  final ValueChanged<ThinkingEffort?> onThinkingEffortChanged;
  final VoidCallback onOpenPlatforms;

  @override
  State<ComposerBar> createState() => _ComposerBarState();
}

class _ComposerBarState extends State<ComposerBar> {
  final _textController = TextEditingController();
  final _focusNode = FocusNode();
  final _filePicker = FilePickerService();
  final List<ChatAttachment> _attachments = [];

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment({bool imagesOnly = false}) async {
    try {
      final result = await _filePicker.pickAttachments(imagesOnly: imagesOnly);
      if (!mounted) return;
      if (result.attachments.isNotEmpty) {
        setState(() => _attachments.addAll(result.attachments));
      }
      if (result.skipped.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Skipped: ${result.skipped.join(', ')}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick file: $e')),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!widget.hasPlatforms) {
      widget.onOpenPlatforms();
      return;
    }
    final text = _textController.text.trim();
    if (text.isEmpty && _attachments.isEmpty) return;
    final currentAtts = List<ChatAttachment>.from(_attachments);
    _textController.clear();
    setState(() => _attachments.clear());
    await widget.onSend(text, currentAtts);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.enter &&
        event.logicalKey != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }

    final isShift = HardwareKeyboard.instance.isShiftPressed;
    final isCtrlOrMeta = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;

    final isDesktopOrWeb = kIsWeb ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows;

    if (isDesktopOrWeb && ((widget.enterToSend && !isShift) || isCtrlOrMeta)) {
      _submit();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_attachments.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final att in _attachments)
                        InputChip(
                          avatar: Icon(
                            att.isImage ? Icons.image : Icons.description,
                            size: 16,
                          ),
                          label: Text(att.name),
                          onDeleted: () => setState(
                            () => _attachments.removeWhere((a) => a.id == att.id),
                          ),
                        ),
                    ],
                  ),
                ),
              Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.8),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                child: Column(
                  children: [
                    Focus(
                      onKeyEvent: _handleKeyEvent,
                      child: TextField(
                        controller: _textController,
                        focusNode: _focusNode,
                        minLines: 1,
                        maxLines: 6,
                        textInputAction: TextInputAction.newline,
                        decoration: InputDecoration(
                          hintText: widget.hasPlatforms
                              ? 'Ask one or multiple AI models…'
                              : 'Add an AI platform to start chatting…',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Attach file',
                          onPressed: () => _pickAttachment(),
                          icon: const Icon(Icons.attach_file_rounded, size: 20),
                        ),
                        IconButton(
                          tooltip: 'Attach image',
                          onPressed: () => _pickAttachment(imagesOnly: true),
                          icon: const Icon(Icons.image_outlined, size: 20),
                        ),
                        PopupMenuButton<ThinkingEffort?>(
                          tooltip: 'Thinking effort override',
                          onSelected: widget.onThinkingEffortChanged,
                          itemBuilder: (_) => [
                            const PopupMenuItem<ThinkingEffort?>(
                              value: null,
                              child: Text('Profile default'),
                            ),
                            for (final e in ThinkingEffort.values)
                              PopupMenuItem<ThinkingEffort?>(
                                value: e,
                                child: Text('Thinking: ${e.label}'),
                              ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: widget.thinkingEffortOverride != null
                                  ? scheme.secondaryContainer
                                  : scheme.surfaceContainerHighest
                                      .withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.psychology_outlined,
                                  size: 16,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  widget.thinkingEffortOverride?.label ?? 'Auto',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (widget.isStreaming)
                          FilledButton.tonalIcon(
                            onPressed: widget.onStopAll,
                            icon: const Icon(Icons.stop_circle_outlined, size: 18),
                            label: const Text('Stop all'),
                          )
                        else
                          FilledButton.icon(
                            onPressed: _submit,
                            icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                            label: const Text('Send'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
