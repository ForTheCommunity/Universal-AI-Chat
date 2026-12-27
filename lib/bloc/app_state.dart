import 'package:freezed_annotation/freezed_annotation.dart';

import '../models/ai_platform.dart';
import '../models/app_settings.dart';
import '../models/chat_models.dart';

part 'app_state.freezed.dart';

enum VaultStatus {
  loading,
  needsSetup,
  locked,
  unlocked,
}

@freezed
abstract class AppState with _$AppState {
  const AppState._();

  const factory AppState({
    @Default(false) bool initialized,
    @Default(VaultStatus.loading) VaultStatus vaultStatus,
    @Default(false) bool pinProtectionEnabled,
    String? vaultError,
    @Default('') String dataDirectoryPath,
    @Default(<AiPlatform>[]) List<AiPlatform> platforms,
    @Default(<ChatRoom>[]) List<ChatRoom> chats,
    @Default(AppSettings()) AppSettings settings,
    String? activeChatId,
    @Default(<String>{}) Set<String> streamingMessageIds,
  }) = _AppState;

  List<AiPlatform> get enabledPlatforms =>
      platforms.where((p) => p.enabled).toList();

  Map<String, AiPlatform> get platformsByUid =>
      {for (final p in platforms) p.uid: p};

  ChatRoom? get activeChat {
    if (activeChatId == null) return null;
    for (final c in chats) {
      if (c.id == activeChatId) return c;
    }
    return null;
  }

  bool isMessageStreaming(String messageId) =>
      streamingMessageIds.contains(messageId);

  bool isChatStreaming(String chatId) {
    for (final c in chats) {
      if (c.id == chatId) {
        return c.messages.any((m) => streamingMessageIds.contains(m.id));
      }
    }
    return false;
  }
}
