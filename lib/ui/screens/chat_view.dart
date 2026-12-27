import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../bloc/app_bloc.dart';
import '../../bloc/app_event.dart';
import '../../bloc/app_state.dart';
import '../../models/ai_platform.dart';
import '../../models/chat_models.dart';
import '../../services/file_picker_service.dart';
import '../widgets/composer_bar.dart';
import '../widgets/message_card.dart';
import '../widgets/platform_avatar.dart';

class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.onOpenPlatforms,
    this.leadingAction,
  });

  final VoidCallback onOpenPlatforms;
  final Widget? leadingAction;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _scrollController = ScrollController();
  int _lastMessageCount = 0;

  static const _starterPrompts = [
    (
      icon: Icons.compare_arrows_rounded,
      title: 'Compare explanations',
      prompt:
          'Explain how WebSockets differ from Server-Sent Events in 5 concise bullet points.',
    ),
    (
      icon: Icons.code_rounded,
      title: 'Write cross-platform code',
      prompt:
          'Write a clean Dart function to retry an async HTTP call with exponential backoff and jitter.',
    ),
    (
      icon: Icons.lightbulb_outline_rounded,
      title: 'Brainstorm architecture',
      prompt:
          'Give me 3 creative ways to design an offline-first sync engine for a mobile + desktop app.',
    ),
  ];

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppBloc, AppState>(
      builder: (context, state) {
        final bloc = context.read<AppBloc>();
        final chat = state.activeChat;
        final platforms = state.platforms;
        final platformsByUid = state.platformsByUid;
        final settings = state.settings;

        if (chat != null && chat.messages.length != _lastMessageCount) {
          _lastMessageCount = chat.messages.length;
          _scrollToBottom();
        }

        final turns =
            chat == null ? const <_ChatTurn>[] : _groupTurns(chat.messages);
        final isStreaming = chat != null && state.isChatStreaming(chat.id);

        return Column(
          children: [
            _ChatHeader(
              chat: chat,
              allPlatforms: platforms,
              platformsByUid: platformsByUid,
              preferSideBySide: settings.preferSideBySide,
              leadingAction: widget.leadingAction,
              onToggleSideBySide: () => bloc.add(
                AppEvent.settingsUpdated(
                  settings.copyWith(
                    preferSideBySide: !settings.preferSideBySide,
                  ),
                ),
              ),
              onPickPlatforms: () => _openPlatformPicker(context, state, chat),
              onRename:
                  chat == null ? null : () => _renameChat(context, bloc, chat),
              onTogglePin: chat == null
                  ? null
                  : () => bloc.add(AppEvent.chatPinToggled(chat.id)),
              onDuplicate: chat == null
                  ? null
                  : () => bloc.add(AppEvent.chatDuplicated(chat.id)),
              onExport:
                  chat == null ? null : () => _exportChat(context, bloc, chat),
              onDelete:
                  chat == null ? null : () => _confirmDeleteChat(context, bloc, chat),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final useSideBySide =
                      settings.preferSideBySide && constraints.maxWidth >= 760;

                  if (turns.isEmpty) {
                    return _EmptyChatCanvas(
                      hasPlatforms: platforms.isNotEmpty,
                      activePlatforms: chat == null
                          ? state.enabledPlatforms.take(2).toList()
                          : chat.platformUids
                              .map((id) => platformsByUid[id])
                              .whereType<AiPlatform>()
                              .toList(),
                      onPromptSelected: (p) =>
                          bloc.add(AppEvent.messageSent(text: p)),
                      onOpenPlatforms: widget.onOpenPlatforms,
                    );
                  }

                  return ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: turns.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 18),
                    itemBuilder: (context, index) {
                      final turn = turns[index];
                      return Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: useSideBySide ? 1280 : 900,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (turn.userMessage != null)
                                UserMessageBubble(message: turn.userMessage!),
                              if (turn.assistantMessages.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                if (useSideBySide &&
                                    turn.assistantMessages.length > 1)
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (var i = 0;
                                          i < turn.assistantMessages.length;
                                          i++) ...[
                                        if (i > 0) const SizedBox(width: 12),
                                        Expanded(
                                          child: _buildAssistantCard(
                                            bloc,
                                            state,
                                            chat!.id,
                                            turn.assistantMessages[i],
                                            platformsByUid,
                                          ),
                                        ),
                                      ],
                                    ],
                                  )
                                else
                                  Column(
                                    children: [
                                      for (var i = 0;
                                          i < turn.assistantMessages.length;
                                          i++) ...[
                                        if (i > 0) const SizedBox(height: 10),
                                        _buildAssistantCard(
                                          bloc,
                                          state,
                                          chat!.id,
                                          turn.assistantMessages[i],
                                          platformsByUid,
                                        ),
                                      ],
                                    ],
                                  ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            ComposerBar(
              isStreaming: isStreaming,
              hasPlatforms: state.enabledPlatforms.isNotEmpty,
              enterToSend: settings.enterToSend,
              thinkingEffortOverride: chat?.thinkingEffortOverride,
              onSend: (text, attachments) async {
                bloc.add(
                  AppEvent.messageSent(text: text, attachments: attachments),
                );
                _scrollToBottom();
              },
              onStopAll: () {
                if (chat != null) bloc.add(AppEvent.chatStopped(chat.id));
              },
              onThinkingEffortChanged: (effort) {
                if (chat != null) {
                  bloc.add(
                    AppEvent.chatThinkingEffortUpdated(
                      chatId: chat.id,
                      effort: effort,
                    ),
                  );
                }
              },
              onOpenPlatforms: widget.onOpenPlatforms,
            ),
          ],
        );
      },
    );
  }

  Widget _buildAssistantCard(
    AppBloc bloc,
    AppState state,
    String chatId,
    ChatMessage msg,
    Map<String, AiPlatform> platformsByUid,
  ) {
    return AssistantMessageCard(
      message: msg,
      platform: msg.platformUid == null ? null : platformsByUid[msg.platformUid],
      isStreaming: state.isMessageStreaming(msg.id),
      onRegenerate: () => bloc.add(
        AppEvent.messageRegenerated(chatId: chatId, messageId: msg.id),
      ),
      onStop: () => bloc.add(AppEvent.messageStopped(msg.id)),
      onSelectRevision: (revIdx) => bloc.add(
        AppEvent.revisionSelected(
          chatId: chatId,
          messageId: msg.id,
          revisionIndex: revIdx,
        ),
      ),
    );
  }

  List<_ChatTurn> _groupTurns(List<ChatMessage> messages) {
    final turns = <_ChatTurn>[];
    final byId = <String, _ChatTurn>{};

    for (final msg in messages) {
      final turn = byId.putIfAbsent(msg.turnId, () {
        final created = _ChatTurn(turnId: msg.turnId);
        turns.add(created);
        return created;
      });
      if (msg.isUser) {
        turn.userMessage = msg;
      } else {
        turn.assistantMessages.add(msg);
      }
    }
    return turns;
  }

  Future<void> _openPlatformPicker(
    BuildContext context,
    AppState state,
    ChatRoom? chat,
  ) async {
    final bloc = context.read<AppBloc>();
    final all = state.enabledPlatforms;
    if (all.isEmpty) {
      widget.onOpenPlatforms();
      return;
    }

    final selected = Set<String>.from(
      chat?.platformUids ?? all.take(2).map((p) => p.uid),
    );

    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Select Models for This Chat'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final p in all)
                    CheckboxListTile(
                      value: selected.contains(p.uid),
                      secondary:
                          PlatformAvatar(providerType: p.providerType, size: 30),
                      title: Text(p.name),
                      subtitle: Text(
                        p.model,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            selected.add(p.uid);
                          } else if (selected.length > 1) {
                            selected.remove(p.uid);
                          }
                        });
                      },
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected.toList()),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );

    if (result != null && result.isNotEmpty) {
      if (chat == null) {
        bloc.add(AppEvent.chatCreated(platformUids: result));
      } else {
        bloc.add(
          AppEvent.chatPlatformsUpdated(
            chatId: chat.id,
            platformUids: result,
          ),
        );
      }
    }
  }

  Future<void> _renameChat(
    BuildContext context,
    AppBloc bloc,
    ChatRoom chat,
  ) async {
    final ctrl = TextEditingController(text: chat.title);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Chat'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Chat Title'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (updated != null && updated.trim().isNotEmpty) {
      bloc.add(AppEvent.chatRenamed(chatId: chat.id, newTitle: updated));
    }
  }

  Future<void> _confirmDeleteChat(
    BuildContext context,
    AppBloc bloc,
    ChatRoom chat,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Chat?'),
        content: Text(
          'Permanently delete "${chat.title}"? Its local Markdown file will also be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      bloc.add(AppEvent.chatDeleted(chat.id));
    }
  }

  Future<void> _exportChat(
    BuildContext context,
    AppBloc bloc,
    ChatRoom chat,
  ) async {
    final md = bloc.exportChatAsMarkdown(chat.id);
    try {
      final savedLocation = await FilePickerService().saveMarkdownFile(
        suggestedFileName: chat.title,
        markdownContent: md,
      );
      if (!context.mounted || savedLocation == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exported Markdown to $savedLocation')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to export Markdown: $e')),
      );
    }
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.chat,
    required this.allPlatforms,
    required this.platformsByUid,
    required this.preferSideBySide,
    required this.onToggleSideBySide,
    required this.onPickPlatforms,
    this.leadingAction,
    this.onRename,
    this.onTogglePin,
    this.onDuplicate,
    this.onExport,
    this.onDelete,
  });

  final ChatRoom? chat;
  final List<AiPlatform> allPlatforms;
  final Map<String, AiPlatform> platformsByUid;
  final bool preferSideBySide;
  final VoidCallback onToggleSideBySide;
  final VoidCallback onPickPlatforms;
  final Widget? leadingAction;
  final VoidCallback? onRename;
  final VoidCallback? onTogglePin;
  final VoidCallback? onDuplicate;
  final VoidCallback? onExport;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selectedPlatforms = (chat?.platformUids ?? const <String>[])
        .map((id) => platformsByUid[id])
        .whereType<AiPlatform>()
        .toList();

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Row(
        children: [
          if (leadingAction != null) ...[
            leadingAction!,
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chat?.title ?? 'Universal AI Chat',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                InkWell(
                  onTap: onPickPlatforms,
                  borderRadius: BorderRadius.circular(6),
                  child: Text(
                    selectedPlatforms.isEmpty
                        ? 'Tap to choose AI models'
                        : selectedPlatforms.map((p) => p.name).join('  •  '),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Choose models for this chat',
            onPressed: onPickPlatforms,
            icon: Badge(
              label: Text('${selectedPlatforms.length}'),
              isLabelVisible: selectedPlatforms.isNotEmpty,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
          if (MediaQuery.sizeOf(context).width >= 760)
            IconButton(
              tooltip: preferSideBySide
                  ? 'Switch to stacked replies'
                  : 'Switch to side-by-side comparison',
              onPressed: onToggleSideBySide,
              icon: Icon(
                preferSideBySide
                    ? Icons.view_column_rounded
                    : Icons.view_agenda_outlined,
              ),
            ),
          if (chat != null)
            PopupMenuButton<String>(
              onSelected: (value) {
                switch (value) {
                  case 'rename':
                    onRename?.call();
                  case 'pin':
                    onTogglePin?.call();
                  case 'duplicate':
                    onDuplicate?.call();
                  case 'export':
                    onExport?.call();
                  case 'delete':
                    onDelete?.call();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(
                  value: 'pin',
                  child: Text(chat!.pinned ? 'Unpin chat' : 'Pin chat'),
                ),
                const PopupMenuItem(
                  value: 'duplicate',
                  child: Text('Duplicate chat'),
                ),
                const PopupMenuItem(
                  value: 'export',
                  child: Text('Export as Markdown'),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete chat',
                    style: TextStyle(color: scheme.error),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _EmptyChatCanvas extends StatelessWidget {
  const _EmptyChatCanvas({
    required this.hasPlatforms,
    required this.activePlatforms,
    required this.onPromptSelected,
    required this.onOpenPlatforms,
  });

  final bool hasPlatforms;
  final List<AiPlatform> activePlatforms;
  final ValueChanged<String> onPromptSelected;
  final VoidCallback onOpenPlatforms;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 30,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                hasPlatforms
                    ? 'Ask once, compare everywhere'
                    : 'Connect your first AI provider',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                hasPlatforms
                    ? 'Stream replies from multiple models in parallel with optional reasoning traces and agent tools.'
                    : 'Configure OpenAI, Anthropic Claude, Google Gemini, Groq, Mistral, OpenRouter, or local Ollama.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
              ),
              if (activePlatforms.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final p in activePlatforms)
                      Chip(
                        avatar: PlatformAvatar(
                          providerType: p.providerType,
                          size: 20,
                        ),
                        label: Text('${p.name} (${p.model})'),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              if (!hasPlatforms)
                FilledButton.icon(
                  onPressed: onOpenPlatforms,
                  icon: const Icon(Icons.add),
                  label: const Text('Configure AI Platforms'),
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final item in _ChatViewState._starterPrompts)
                      SizedBox(
                        width: 210,
                        child: Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => onPromptSelected(item.prompt),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    item.icon,
                                    size: 20,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    item.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.prompt,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatTurn {
  _ChatTurn({required this.turnId});
  final String turnId;
  ChatMessage? userMessage;
  final List<ChatMessage> assistantMessages = [];
}
