import 'package:freezed_annotation/freezed_annotation.dart';

import '../models/ai_platform.dart';
import '../models/app_settings.dart';
import '../models/chat_attachment.dart';
import '../models/thinking_effort.dart';
import '../models/tool_models.dart';

part 'app_event.freezed.dart';

@freezed
sealed class AppEvent with _$AppEvent {
  const factory AppEvent.started() = AppStarted;

  // PIN-encrypted credentials vault lifecycle
  const factory AppEvent.vaultPinCreated(String pin) = AppVaultPinCreated;

  const factory AppEvent.vaultUnlocked(String pin) = AppVaultUnlocked;

  const factory AppEvent.vaultLocked() = AppVaultLocked;

  const factory AppEvent.settingsUpdated(AppSettings settings) =
      AppSettingsUpdated;

  const factory AppEvent.onboardingCompleted() = AppOnboardingCompleted;

  // Platforms
  const factory AppEvent.platformAdded(AiPlatform platform) = AppPlatformAdded;

  const factory AppEvent.platformUpdated(AiPlatform platform) =
      AppPlatformUpdated;

  const factory AppEvent.platformDeleted(String uid) = AppPlatformDeleted;

  // Chat rooms
  const factory AppEvent.chatCreated({
    List<String>? platformUids,
    @Default('New Chat') String title,
  }) = AppChatCreated;

  const factory AppEvent.chatSelected(String? chatId) = AppChatSelected;

  const factory AppEvent.chatRenamed({
    required String chatId,
    required String newTitle,
  }) = AppChatRenamed;

  const factory AppEvent.chatPinToggled(String chatId) = AppChatPinToggled;

  const factory AppEvent.chatPlatformsUpdated({
    required String chatId,
    required List<String> platformUids,
  }) = AppChatPlatformsUpdated;

  const factory AppEvent.chatThinkingEffortUpdated({
    required String chatId,
    ThinkingEffort? effort,
  }) = AppChatThinkingEffortUpdated;

  const factory AppEvent.chatDuplicated(String chatId) = AppChatDuplicated;

  const factory AppEvent.chatDeleted(String chatId) = AppChatDeleted;

  const factory AppEvent.allChatsCleared() = AppAllChatsCleared;

  // Messaging & parallel agent runs
  const factory AppEvent.messageSent({
    required String text,
    @Default(<ChatAttachment>[]) List<ChatAttachment> attachments,
  }) = AppMessageSent;

  const factory AppEvent.messageRegenerated({
    required String chatId,
    required String messageId,
  }) = AppMessageRegenerated;

  const factory AppEvent.revisionSelected({
    required String chatId,
    required String messageId,
    required int revisionIndex,
  }) = AppRevisionSelected;

  const factory AppEvent.messageStopped(String messageId) = AppMessageStopped;

  const factory AppEvent.chatStopped(String chatId) = AppChatStopped;

  // Internal streaming events emitted by background agent runs
  const factory AppEvent.streamMessagePatched({
    required String chatId,
    required String messageId,
    String? content,
    String? thoughts,
    List<ChatAttachment>? attachments,
    List<ToolTraceItem>? toolTraces,
    String? error,
  }) = AppStreamMessagePatched;

  const factory AppEvent.streamRunFinished({
    required String chatId,
    required String messageId,
  }) = AppStreamRunFinished;
}
