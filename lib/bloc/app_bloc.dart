import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../models/ai_platform.dart';
import '../models/chat_attachment.dart';
import '../models/chat_models.dart';
import '../models/tool_models.dart';
import '../services/credentials_vault.dart';
import '../services/markdown_export.dart';
import '../services/providers/provider_client.dart';
import '../services/providers/provider_registry.dart';
import '../services/storage_service.dart';
import '../services/tools/tool_executor.dart';
import 'app_event.dart';
import 'app_state.dart';

/// Central BLoC managing the PIN-encrypted credentials vault, platforms,
/// per-chat Markdown files, tool connections, settings, and parallel agent runs.
class AppBloc extends Bloc<AppEvent, AppState> {
  AppBloc({
    StorageService? storage,
    ProviderRegistry? providerRegistry,
    ToolExecutor? toolExecutor,
  })  : _storage = storage ?? StorageService(),
        _providerRegistry = providerRegistry ?? ProviderRegistry(),
        _toolExecutor = toolExecutor ?? ToolExecutor(),
        super(const AppState()) {
    on<AppStarted>(_onStarted);
    on<AppVaultPinCreated>(_onVaultPinCreated);
    on<AppVaultUnlocked>(_onVaultUnlocked);
    on<AppVaultLocked>(_onVaultLocked);

    on<AppSettingsUpdated>(_onSettingsUpdated);
    on<AppOnboardingCompleted>(_onOnboardingCompleted);

    on<AppPlatformAdded>(_onPlatformAdded);
    on<AppPlatformUpdated>(_onPlatformUpdated);
    on<AppPlatformDeleted>(_onPlatformDeleted);

    on<AppChatCreated>(_onChatCreated);
    on<AppChatSelected>(_onChatSelected);
    on<AppChatRenamed>(_onChatRenamed);
    on<AppChatPinToggled>(_onChatPinToggled);
    on<AppChatPlatformsUpdated>(_onChatPlatformsUpdated);
    on<AppChatThinkingEffortUpdated>(_onChatThinkingEffortUpdated);
    on<AppChatDuplicated>(_onChatDuplicated);
    on<AppChatDeleted>(_onChatDeleted);
    on<AppAllChatsCleared>(_onAllChatsCleared);

    on<AppMessageSent>(_onMessageSent);
    on<AppMessageRegenerated>(_onMessageRegenerated);
    on<AppRevisionSelected>(_onRevisionSelected);
    on<AppMessageStopped>(_onMessageStopped);
    on<AppChatStopped>(_onChatStopped);

    on<AppStreamMessagePatched>(_onStreamMessagePatched);
    on<AppStreamRunFinished>(_onStreamRunFinished);
  }

  static const _uuid = Uuid();
  static const int _maxAgentRounds = 8;
  static const int _maxToolCallsPerRun = 24;

  final StorageService _storage;
  final ProviderRegistry _providerRegistry;
  final ToolExecutor _toolExecutor;

  final Map<String, RunCancellationToken> _activeRuns = {};

  @override
  Future<void> close() {
    for (final token in _activeRuns.values) {
      token.cancel();
    }
    _activeRuns.clear();
    return super.close();
  }


  // Direct query / utility helpers
  Future<List<String>> fetchModelsForPlatform(AiPlatform platform) {
    final client = _providerRegistry.clientFor(platform);
    return client.fetchModels(platform);
  }

  Future<void> changeVaultPin({
    required String currentPin,
    required String newPin,
  }) =>
      _storage.changeVaultPin(currentPin: currentPin, newPin: newPin);

  String exportChatAsMarkdown(String chatId) {
    final chat = _findChat(state.chats, chatId);
    if (chat == null) return '';
    return MarkdownExporter.exportChat(chat, state.platformsByUid);
  }


  // Lifecycle & PIN Vault
  Future<void> _onStarted(AppStarted event, Emitter<AppState> emit) async {
    final settings = await _storage.loadSettings();
    final dataDir = await _storage.getDataDirectoryPath();
    final pinEnabled = _storage.requiresPinProtection;

    if (!pinEnabled) {
      await _storage.loadMobileCredentialsIfNeeded();
      await _loadUnlockedData(
        emit,
        settings: settings,
        dataDir: dataDir,
        pinEnabled: false,
      );
      return;
    }

    final hasVault = await _storage.hasCredentialsVault();

    if (_storage.isVaultUnlocked) {
      await _loadUnlockedData(
        emit,
        settings: settings,
        dataDir: dataDir,
        pinEnabled: true,
      );
      return;
    }

    emit(
      state.copyWith(
        settings: settings,
        dataDirectoryPath: dataDir,
        pinProtectionEnabled: true,
        vaultStatus: hasVault ? VaultStatus.locked : VaultStatus.needsSetup,
        vaultError: null,
      ),
    );
  }

  Future<void> _onVaultPinCreated(
    AppVaultPinCreated event,
    Emitter<AppState> emit,
  ) async {
    try {
      await _storage.createVaultWithPin(event.pin);
      final settings = await _storage.loadSettings();
      final dataDir = await _storage.getDataDirectoryPath();
      await _loadUnlockedData(
        emit,
        settings: settings,
        dataDir: dataDir,
        pinEnabled: true,
      );
    } on InvalidPinException catch (e) {
      emit(state.copyWith(vaultError: e.message));
    } catch (e) {
      emit(state.copyWith(vaultError: 'Could not create vault: $e'));
    }
  }

  Future<void> _onVaultUnlocked(
    AppVaultUnlocked event,
    Emitter<AppState> emit,
  ) async {
    try {
      await _storage.unlockVaultWithPin(event.pin);
      final settings = await _storage.loadSettings();
      final dataDir = await _storage.getDataDirectoryPath();
      await _loadUnlockedData(
        emit,
        settings: settings,
        dataDir: dataDir,
        pinEnabled: true,
      );
    } on InvalidPinException catch (e) {
      emit(state.copyWith(vaultError: e.message));
    } catch (e) {
      emit(state.copyWith(vaultError: 'Failed to unlock vault: $e'));
    }
  }

  void _onVaultLocked(AppVaultLocked event, Emitter<AppState> emit) {
    for (final token in _activeRuns.values) {
      token.cancel();
    }
    _activeRuns.clear();
    _storage.lockVault();
    emit(
      state.copyWith(
        vaultStatus: VaultStatus.locked,
        vaultError: null,
        initialized: false,
        platforms: const [],
        chats: const [],
        activeChatId: null,
        streamingMessageIds: const {},
      ),
    );
  }

  Future<void> _loadUnlockedData(
    Emitter<AppState> emit, {
    required dynamic settings,
    required String dataDir,
    required bool pinEnabled,
  }) async {
    final platforms = await _storage.loadPlatforms();
    final chats = _sortedChats(await _storage.loadChats());

    emit(
      state.copyWith(
        initialized: true,
        vaultStatus: VaultStatus.unlocked,
        pinProtectionEnabled: pinEnabled,
        vaultError: null,
        dataDirectoryPath: dataDir,
        platforms: platforms,
        chats: chats,
        settings: settings,
        activeChatId: chats.isNotEmpty ? chats.first.id : null,
      ),
    );
  }


  // Settings & Onboarding
  Future<void> _onSettingsUpdated(
    AppSettingsUpdated event,
    Emitter<AppState> emit,
  ) async {
    emit(state.copyWith(settings: event.settings));
    await _storage.saveSettings(event.settings);
  }

  Future<void> _onOnboardingCompleted(
    AppOnboardingCompleted event,
    Emitter<AppState> emit,
  ) async {
    if (state.settings.hasCompletedOnboarding) return;
    final updated = state.settings.copyWith(hasCompletedOnboarding: true);
    emit(state.copyWith(settings: updated));
    await _storage.saveSettings(updated);
  }

// AI Platforms
 
  Future<void> _onPlatformAdded(
    AppPlatformAdded event,
    Emitter<AppState> emit,
  ) async {
    final withUid = event.platform.uid.isEmpty
        ? event.platform.copyWith(uid: _uuid.v4())
        : event.platform;
    final updated = [...state.platforms, withUid];
    emit(state.copyWith(platforms: updated));
    await _storage.savePlatforms(updated);
  }

  Future<void> _onPlatformUpdated(
    AppPlatformUpdated event,
    Emitter<AppState> emit,
  ) async {
    final updated = state.platforms
        .map((p) => p.uid == event.platform.uid ? event.platform : p)
        .toList();
    emit(state.copyWith(platforms: updated));
    await _storage.savePlatforms(updated);
  }

  Future<void> _onPlatformDeleted(
    AppPlatformDeleted event,
    Emitter<AppState> emit,
  ) async {
    final updatedPlatforms =
        state.platforms.where((p) => p.uid != event.uid).toList();
    final updatedChats = state.chats
        .map(
          (c) => c.copyWith(
            platformUids: c.platformUids.where((id) => id != event.uid).toList(),
          ),
        )
        .toList();
    emit(state.copyWith(platforms: updatedPlatforms, chats: updatedChats));
    final platformMap = {for (final p in updatedPlatforms) p.uid: p};
    await Future.wait([
      _storage.savePlatforms(updatedPlatforms),
      _storage.saveAllChats(updatedChats, platformMap),
    ]);
  }

 
  // Chat Rooms (each chat persisted as `chats/<chat_id>.md`)

  Future<void> _onChatCreated(
    AppChatCreated event,
    Emitter<AppState> emit,
  ) async {
    final selected =
        (event.platformUids != null && event.platformUids!.isNotEmpty)
            ? event.platformUids!
            : state.enabledPlatforms.take(2).map((p) => p.uid).toList();
    final now = DateTime.now();
    final room = ChatRoom(
      id: _uuid.v4(),
      title: event.title,
      platformUids: selected,
      messages: const [],
      createdAt: now,
      updatedAt: now,
    );
    final updated = _sortedChats([room, ...state.chats]);
    emit(state.copyWith(chats: updated, activeChatId: room.id));
    await _storage.saveChat(room, state.platformsByUid);
  }

  void _onChatSelected(AppChatSelected event, Emitter<AppState> emit) {
    emit(state.copyWith(activeChatId: event.chatId));
  }

  Future<void> _onChatRenamed(
    AppChatRenamed event,
    Emitter<AppState> emit,
  ) async {
    final trimmed = event.newTitle.trim();
    if (trimmed.isEmpty) return;
    final updated = _mapChat(
      state.chats,
      event.chatId,
      (c) => c.copyWith(title: trimmed),
    );
    emit(state.copyWith(chats: updated));
    final room = _findChat(updated, event.chatId);
    if (room != null) await _storage.saveChat(room, state.platformsByUid);
  }

  Future<void> _onChatPinToggled(
    AppChatPinToggled event,
    Emitter<AppState> emit,
  ) async {
    final updated = _sortedChats(
      _mapChat(state.chats, event.chatId, (c) => c.copyWith(pinned: !c.pinned)),
    );
    emit(state.copyWith(chats: updated));
    final room = _findChat(updated, event.chatId);
    if (room != null) await _storage.saveChat(room, state.platformsByUid);
  }

  Future<void> _onChatPlatformsUpdated(
    AppChatPlatformsUpdated event,
    Emitter<AppState> emit,
  ) async {
    final updated = _mapChat(
      state.chats,
      event.chatId,
      (c) => c.copyWith(platformUids: event.platformUids),
    );
    emit(state.copyWith(chats: updated));
    final room = _findChat(updated, event.chatId);
    if (room != null) await _storage.saveChat(room, state.platformsByUid);
  }

  Future<void> _onChatThinkingEffortUpdated(
    AppChatThinkingEffortUpdated event,
    Emitter<AppState> emit,
  ) async {
    final updated = _mapChat(
      state.chats,
      event.chatId,
      (c) => event.effort == null
          ? c.copyWith(clearThinkingEffort: true)
          : c.copyWith(thinkingEffortOverride: event.effort),
    );
    emit(state.copyWith(chats: updated));
    final room = _findChat(updated, event.chatId);
    if (room != null) await _storage.saveChat(room, state.platformsByUid);
  }

  Future<void> _onChatDuplicated(
    AppChatDuplicated event,
    Emitter<AppState> emit,
  ) async {
    final original = _findChat(state.chats, event.chatId);
    if (original == null) return;
    final now = DateTime.now();
    final turnIdMap = <String, String>{};
    final clonedMessages = original.messages.map((m) {
      final newTurnId = turnIdMap.putIfAbsent(m.turnId, () => _uuid.v4());
      return m.copyWith(id: _uuid.v4(), turnId: newTurnId);
    }).toList();

    final copy = ChatRoom(
      id: _uuid.v4(),
      title: '${original.title} (Copy)',
      platformUids: List<String>.from(original.platformUids),
      messages: clonedMessages,
      createdAt: now,
      updatedAt: now,
      thinkingEffortOverride: original.thinkingEffortOverride,
    );
    final updated = _sortedChats([copy, ...state.chats]);
    emit(state.copyWith(chats: updated, activeChatId: copy.id));
    await _storage.saveChat(copy, state.platformsByUid);
  }

  Future<void> _onChatDeleted(
    AppChatDeleted event,
    Emitter<AppState> emit,
  ) async {
    final chat = _findChat(state.chats, event.chatId);
    final nextStreaming = Set<String>.from(state.streamingMessageIds);
    if (chat != null) {
      for (final msg in chat.messages) {
        _activeRuns.remove(msg.id)?.cancel();
        nextStreaming.remove(msg.id);
      }
    }
    final updated = state.chats.where((c) => c.id != event.chatId).toList();
    final nextActive = state.activeChatId == event.chatId
        ? (updated.isNotEmpty ? updated.first.id : null)
        : state.activeChatId;
    emit(
      state.copyWith(
        chats: updated,
        activeChatId: nextActive,
        streamingMessageIds: nextStreaming,
      ),
    );
    await _storage.deleteChatFile(event.chatId);
  }

  Future<void> _onAllChatsCleared(
    AppAllChatsCleared event,
    Emitter<AppState> emit,
  ) async {
    for (final token in _activeRuns.values) {
      token.cancel();
    }
    _activeRuns.clear();
    emit(
      state.copyWith(
        chats: const [],
        activeChatId: null,
        streamingMessageIds: const {},
      ),
    );
    await _storage.clearAllChats();
  }


  // Messaging & Parallel Multi-Provider Agent Execution
  Future<void> _onMessageSent(
    AppMessageSent event,
    Emitter<AppState> emit,
  ) async {
    final trimmed = event.text.trim();
    if (trimmed.isEmpty && event.attachments.isEmpty) return;

    var chats = List<ChatRoom>.from(state.chats);
    var chat = state.activeChat;
    if (chat == null) {
      final now = DateTime.now();
      chat = ChatRoom(
        id: _uuid.v4(),
        title: 'New Chat',
        platformUids: state.enabledPlatforms.take(2).map((p) => p.uid).toList(),
        messages: const [],
        createdAt: now,
        updatedAt: now,
      );
      chats = [chat, ...chats];
    }

    final map = state.platformsByUid;
    var targetPlatforms = chat.platformUids
        .map((uid) => map[uid])
        .whereType<AiPlatform>()
        .toList();

    if (targetPlatforms.isEmpty) {
      targetPlatforms = state.enabledPlatforms.take(1).toList();
      if (targetPlatforms.isEmpty) return;
      chat = chat.copyWith(
        platformUids: targetPlatforms.map((p) => p.uid).toList(),
      );
      chats = _mapChat(chats, chat.id, (_) => chat!);
    }

    final now = DateTime.now();
    final turnId = _uuid.v4();
    final userMsg = ChatMessage(
      id: _uuid.v4(),
      turnId: turnId,
      content: trimmed,
      createdAt: now,
      attachments: event.attachments,
    );

    final placeholders = targetPlatforms
        .map(
          (p) => ChatMessage(
            id: _uuid.v4(),
            turnId: turnId,
            content: '',
            createdAt: now,
            platformUid: p.uid,
            platformNameSnapshot: p.name,
            modelSnapshot: p.model,
          ),
        )
        .toList();

    final autoTitle = chat.messages.isEmpty && chat.title == 'New Chat'
        ? _deriveTitle(trimmed)
        : chat.title;

    final updatedChat = chat.copyWith(
      title: autoTitle,
      updatedAt: now,
      messages: [...chat.messages, userMsg, ...placeholders],
    );

    chats = _sortedChats(_mapChat(chats, updatedChat.id, (_) => updatedChat));

    final nextStreaming = Set<String>.from(state.streamingMessageIds);
    final tokens = <String, RunCancellationToken>{};
    for (final pMsg in placeholders) {
      final token = RunCancellationToken();
      _activeRuns[pMsg.id] = token;
      tokens[pMsg.id] = token;
      nextStreaming.add(pMsg.id);
    }

    emit(
      state.copyWith(
        chats: chats,
        activeChatId: updatedChat.id,
        streamingMessageIds: nextStreaming,
      ),
    );
    await _storage.saveChat(updatedChat, map);

    for (var i = 0; i < targetPlatforms.length; i++) {
      final platform = targetPlatforms[i];
      final assistantMsg = placeholders[i];
      unawaited(
        _runPlatformAgent(
          chatSnapshot: updatedChat,
          platform: platform,
          assistantMessageId: assistantMsg.id,
          turnId: turnId,
          token: tokens[assistantMsg.id]!,
        ),
      );
    }
  }

  Future<void> _onMessageRegenerated(
    AppMessageRegenerated event,
    Emitter<AppState> emit,
  ) async {
    final chat = _findChat(state.chats, event.chatId);
    if (chat == null) return;
    final msg = chat.messages.cast<ChatMessage?>().firstWhere(
          (m) => m?.id == event.messageId,
          orElse: () => null,
        );
    if (msg == null || !msg.isAssistant || msg.platformUid == null) return;

    final platform = state.platformsByUid[msg.platformUid!];
    if (platform == null) return;

    _activeRuns.remove(event.messageId)?.cancel();

    final updatedRevisions = List<AssistantRevision>.from(msg.revisions);
    if (msg.content.isNotEmpty ||
        msg.thoughts.isNotEmpty ||
        msg.attachments.isNotEmpty ||
        msg.toolTraces.isNotEmpty ||
        msg.error != null) {
      updatedRevisions.add(
        AssistantRevision(
          content: msg.content,
          thoughts: msg.thoughts,
          attachments: msg.attachments,
          toolTraces: msg.toolTraces,
          createdAt: msg.createdAt,
          error: msg.error,
        ),
      );
    }

    final updatedChats = _mapMessage(
      state.chats,
      event.chatId,
      event.messageId,
      (m) => m.copyWith(
        content: '',
        thoughts: '',
        attachments: const [],
        toolTraces: const [],
        revisions: updatedRevisions,
        activeRevisionIndex: -1,
        clearError: true,
        platformNameSnapshot: platform.name,
        modelSnapshot: platform.model,
        createdAt: DateTime.now(),
      ),
    );

    final token = RunCancellationToken();
    _activeRuns[event.messageId] = token;
    final nextStreaming = Set<String>.from(state.streamingMessageIds)
      ..add(event.messageId);

    emit(
      state.copyWith(
        chats: updatedChats,
        streamingMessageIds: nextStreaming,
      ),
    );

    final updatedChat = _findChat(updatedChats, event.chatId)!;
    await _storage.saveChat(updatedChat, state.platformsByUid);

    unawaited(
      _runPlatformAgent(
        chatSnapshot: updatedChat,
        platform: platform,
        assistantMessageId: event.messageId,
        turnId: msg.turnId,
        token: token,
      ),
    );
  }

  Future<void> _onRevisionSelected(
    AppRevisionSelected event,
    Emitter<AppState> emit,
  ) async {
    final updated = _mapMessage(
      state.chats,
      event.chatId,
      event.messageId,
      (m) => m.copyWith(activeRevisionIndex: event.revisionIndex),
    );
    emit(state.copyWith(chats: updated));
    final room = _findChat(updated, event.chatId);
    if (room != null) await _storage.saveChat(room, state.platformsByUid);
  }

  void _onMessageStopped(AppMessageStopped event, Emitter<AppState> emit) {
    _activeRuns.remove(event.messageId)?.cancel();
    final nextStreaming = Set<String>.from(state.streamingMessageIds)
      ..remove(event.messageId);
    emit(state.copyWith(streamingMessageIds: nextStreaming));
  }

  void _onChatStopped(AppChatStopped event, Emitter<AppState> emit) {
    final chat = _findChat(state.chats, event.chatId);
    if (chat == null) return;
    final nextStreaming = Set<String>.from(state.streamingMessageIds);
    for (final msg in chat.messages) {
      _activeRuns.remove(msg.id)?.cancel();
      nextStreaming.remove(msg.id);
    }
    emit(state.copyWith(streamingMessageIds: nextStreaming));
  }

  void _onStreamMessagePatched(
    AppStreamMessagePatched event,
    Emitter<AppState> emit,
  ) {
    final updated = _mapMessage(
      state.chats,
      event.chatId,
      event.messageId,
      (m) => m.copyWith(
        content: event.content ?? m.content,
        thoughts: event.thoughts ?? m.thoughts,
        attachments: event.attachments ?? m.attachments,
        toolTraces: event.toolTraces ?? m.toolTraces,
        error: event.error ?? m.error,
      ),
    );
    emit(state.copyWith(chats: updated));
  }

  Future<void> _onStreamRunFinished(
    AppStreamRunFinished event,
    Emitter<AppState> emit,
  ) async {
    _activeRuns.remove(event.messageId);
    final nextStreaming = Set<String>.from(state.streamingMessageIds)
      ..remove(event.messageId);
    final updated = _mapChat(
      state.chats,
      event.chatId,
      (c) => c.copyWith(updatedAt: DateTime.now()),
    );
    emit(
      state.copyWith(
        chats: updated,
        streamingMessageIds: nextStreaming,
      ),
    );
    final room = _findChat(updated, event.chatId);
    if (room != null) await _storage.saveChat(room, state.platformsByUid);
  }

 
  // Background Multi-Round Agent Loop
  Future<void> _runPlatformAgent({
    required ChatRoom chatSnapshot,
    required AiPlatform platform,
    required String assistantMessageId,
    required String turnId,
    required RunCancellationToken token,
  }) async {
    final effectiveEffort =
        chatSnapshot.thinkingEffortOverride ?? platform.thinkingEffort;
    final client = _providerRegistry.clientFor(platform);
    final resolvedTools = _toolExecutor.resolveForPlatform(platform);
    var activeToolDefs =
        resolvedTools.values.map((t) => t.definition).toList();

    final wireMessages = _buildConversationHistory(
      chat: chatSnapshot,
      platformUid: platform.uid,
      upToTurnId: turnId,
    );

    final contentBuf = StringBuffer();
    final thinkingBuf = StringBuffer();
    final generatedAttachments = <ChatAttachment>[];
    final traces = <ToolTraceItem>[];
    var totalToolCalls = 0;
    var didToolFallback = false;

    void patch({
      String? content,
      String? thoughts,
      List<ChatAttachment>? attachments,
      List<ToolTraceItem>? toolTraces,
      String? error,
    }) {
      if (isClosed) return;
      add(
        AppEvent.streamMessagePatched(
          chatId: chatSnapshot.id,
          messageId: assistantMessageId,
          content: content,
          thoughts: thoughts,
          attachments: attachments,
          toolTraces: toolTraces,
          error: error,
        ),
      );
    }

    try {
      for (var round = 0; round < _maxAgentRounds; round++) {
        if (token.isCancelled || isClosed) break;

        final roundText = StringBuffer();
        List<RequestedToolCall>? requestedTools;
        String? roundError;
        var toolUnsupported = false;

        final stream = client.streamChat(
          platform: platform,
          messages: wireMessages,
          effectiveEffort: effectiveEffort,
          tools: activeToolDefs,
          cancellationToken: token,
        );

        await for (final event in stream) {
          if (token.isCancelled || isClosed) break;
          switch (event) {
            case TextDeltaEvent(:final text):
              roundText.write(text);
              contentBuf.write(text);
              patch(content: contentBuf.toString());
            case ThinkingDeltaEvent(:final text):
              thinkingBuf.write(text);
              patch(thoughts: thinkingBuf.toString());
            case ToolCallsEvent(:final toolCalls):
              requestedTools = toolCalls;
            case GeneratedAttachmentEvent(:final attachment):
              generatedAttachments.add(attachment);
              patch(
                attachments: List<ChatAttachment>.from(generatedAttachments),
              );
            case StreamErrorEvent(:final message, :final isToolUnsupported):
              roundError = message;
              toolUnsupported = isToolUnsupported;
            case StreamDoneEvent():
              break;
          }
        }

        if (roundError != null &&
            toolUnsupported &&
            !didToolFallback &&
            round == 0 &&
            activeToolDefs.isNotEmpty) {
          didToolFallback = true;
          activeToolDefs = const [];
          round--;
          continue;
        }

        if (roundError != null) {
          patch(error: roundError);
          break;
        }

        if (token.isCancelled || isClosed) break;
        if (requestedTools == null || requestedTools.isEmpty) break;

        wireMessages.add(
          WireAssistantMessage(
            text: roundText.toString(),
            toolCalls: requestedTools,
          ),
        );

        final batch = requestedTools
            .take(_maxToolCallsPerRun - totalToolCalls)
            .toList();
        if (batch.isEmpty) break;
        totalToolCalls += batch.length;

        final traceStartIndex = traces.length;
        for (final call in batch) {
          final source =
              resolvedTools[call.name]?.definition.sourceLabel ?? 'Tool';
          traces.add(
            ToolTraceItem(
              id: call.id,
              toolName: call.name,
              argumentsJson: call.argumentsJson,
              status: ToolTraceStatus.running,
              sourceLabel: source,
            ),
          );
        }
        patch(toolTraces: List<ToolTraceItem>.from(traces));

        final results = await Future.wait(
          batch.map(
            (call) => _toolExecutor.executeCall(
              resolvedTools: resolvedTools,
              call: call,
            ),
          ),
        );

        for (var i = 0; i < batch.length; i++) {
          final call = batch[i];
          final res = results[i];
          traces[traceStartIndex + i] = traces[traceStartIndex + i].copyWith(
            output: res.output,
            status: res.isError
                ? ToolTraceStatus.failed
                : ToolTraceStatus.completed,
            durationMs: res.durationMs,
          );
          if (res.attachment != null) {
            generatedAttachments.add(res.attachment!);
          }
          wireMessages.add(
            WireToolResultMessage(
              toolCallId: call.id,
              toolName: call.name,
              output: res.output,
              isError: res.isError,
            ),
          );
        }

        patch(
          toolTraces: List<ToolTraceItem>.from(traces),
          attachments: generatedAttachments.isNotEmpty
              ? List<ChatAttachment>.from(generatedAttachments)
              : null,
        );
      }
    } catch (e) {
      if (!token.isCancelled) {
        patch(error: 'Unexpected error: $e');
      }
    } finally {
      if (!isClosed) {
        add(
          AppEvent.streamRunFinished(
            chatId: chatSnapshot.id,
            messageId: assistantMessageId,
          ),
        );
      }
    }
  }

  List<WireMessage> _buildConversationHistory({
    required ChatRoom chat,
    required String platformUid,
    required String upToTurnId,
  }) {
    final wire = <WireMessage>[];
    for (final msg in chat.messages) {
      if (msg.isUser) {
        wire.add(
          WireUserMessage(
            text: msg.content,
            attachments: msg.attachments,
          ),
        );
        if (msg.turnId == upToTurnId) break;
      } else if (msg.platformUid == platformUid) {
        if (msg.turnId == upToTurnId) break;
        final text = msg.effectiveContent;
        if (text.trim().isNotEmpty) {
          wire.add(WireAssistantMessage(text: text));
        }
      }
    }
    return wire;
  }


  // Pure State Transform Helpers
  ChatRoom? _findChat(List<ChatRoom> chats, String chatId) {
    for (final c in chats) {
      if (c.id == chatId) return c;
    }
    return null;
  }

  List<ChatRoom> _mapChat(
    List<ChatRoom> chats,
    String chatId,
    ChatRoom Function(ChatRoom) transform,
  ) {
    return chats.map((c) => c.id == chatId ? transform(c) : c).toList();
  }

  List<ChatRoom> _mapMessage(
    List<ChatRoom> chats,
    String chatId,
    String messageId,
    ChatMessage Function(ChatMessage) transform,
  ) {
    return chats.map((c) {
      if (c.id != chatId) return c;
      return c.copyWith(
        messages: c.messages
            .map((m) => m.id == messageId ? transform(m) : m)
            .toList(),
      );
    }).toList();
  }

  List<ChatRoom> _sortedChats(List<ChatRoom> input) {
    final copy = List<ChatRoom>.from(input);
    copy.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return copy;
  }

  String _deriveTitle(String prompt) {
    final singleLine = prompt.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (singleLine.isEmpty) return 'New Chat';
    if (singleLine.length <= 42) return singleLine;
    return '${singleLine.substring(0, 42)}…';
  }
}
