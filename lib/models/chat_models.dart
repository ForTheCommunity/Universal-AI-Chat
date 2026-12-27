import 'chat_attachment.dart';
import 'thinking_effort.dart';
import 'tool_models.dart';

/// Historical snapshot of an assistant response when regenerated.
class AssistantRevision {
  const AssistantRevision({
    required this.content,
    this.thoughts = '',
    this.attachments = const [],
    this.toolTraces = const [],
    required this.createdAt,
    this.error,
  });

  final String content;
  final String thoughts;
  final List<ChatAttachment> attachments;
  final List<ToolTraceItem> toolTraces;
  final DateTime createdAt;
  final String? error;

  Map<String, dynamic> toJson() => {
        'content': content,
        'thoughts': thoughts,
        'attachments': attachments.map((a) => a.toJson()).toList(),
        'toolTraces': toolTraces.map((t) => t.toJson()).toList(),
        'createdAt': createdAt.millisecondsSinceEpoch,
        'error': error,
      };

  factory AssistantRevision.fromJson(Map<String, dynamic> json) {
    return AssistantRevision(
      content: json['content'] as String? ?? '',
      thoughts: json['thoughts'] as String? ?? '',
      attachments: (json['attachments'] as List<dynamic>?)
              ?.map((e) => ChatAttachment.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      toolTraces: (json['toolTraces'] as List<dynamic>?)
              ?.map((e) => ToolTraceItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (json['createdAt'] as num?)?.toInt() ?? 0,
      ),
      error: json['error'] as String?,
    );
  }
}

/// A single message in a chat room.
/// User messages have `platformUid == null`.
/// Assistant messages have `platformUid != null` and `turnId` linking them to
/// the triggering user message so multiple platforms can answer the same turn.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.turnId,
    required this.content,
    required this.createdAt,
    this.platformUid,
    this.platformNameSnapshot,
    this.modelSnapshot,
    this.thoughts = '',
    this.attachments = const [],
    this.toolTraces = const [],
    this.revisions = const [],
    this.activeRevisionIndex = -1,
    this.error,
  });

  final String id;
  final String turnId;
  final String content;
  final DateTime createdAt;
  final String? platformUid;
  final String? platformNameSnapshot;
  final String? modelSnapshot;
  final String thoughts;
  final List<ChatAttachment> attachments;
  final List<ToolTraceItem> toolTraces;
  final List<AssistantRevision> revisions;

  /// `-1` means the latest (current) content is selected.
  /// `0..revisions.length - 1` selects a historical revision.
  final int activeRevisionIndex;
  final String? error;

  bool get isUser => platformUid == null;
  bool get isAssistant => platformUid != null;

  int get totalRevisions => revisions.length + 1;

  /// 1-based index of the currently viewed revision for UI display.
  int get displayedRevisionNumber =>
      (activeRevisionIndex >= 0 && activeRevisionIndex < revisions.length)
          ? activeRevisionIndex + 1
          : totalRevisions;

  String get effectiveContent =>
      (activeRevisionIndex >= 0 && activeRevisionIndex < revisions.length)
          ? revisions[activeRevisionIndex].content
          : content;

  String get effectiveThoughts =>
      (activeRevisionIndex >= 0 && activeRevisionIndex < revisions.length)
          ? revisions[activeRevisionIndex].thoughts
          : thoughts;

  List<ChatAttachment> get effectiveAttachments =>
      (activeRevisionIndex >= 0 && activeRevisionIndex < revisions.length)
          ? revisions[activeRevisionIndex].attachments
          : attachments;

  List<ToolTraceItem> get effectiveToolTraces =>
      (activeRevisionIndex >= 0 && activeRevisionIndex < revisions.length)
          ? revisions[activeRevisionIndex].toolTraces
          : toolTraces;

  String? get effectiveError =>
      (activeRevisionIndex >= 0 && activeRevisionIndex < revisions.length)
          ? revisions[activeRevisionIndex].error
          : error;

  ChatMessage copyWith({
    String? id,
    String? turnId,
    String? content,
    DateTime? createdAt,
    String? platformUid,
    String? platformNameSnapshot,
    String? modelSnapshot,
    String? thoughts,
    List<ChatAttachment>? attachments,
    List<ToolTraceItem>? toolTraces,
    List<AssistantRevision>? revisions,
    int? activeRevisionIndex,
    String? error,
    bool clearError = false,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      turnId: turnId ?? this.turnId,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      platformUid: platformUid ?? this.platformUid,
      platformNameSnapshot: platformNameSnapshot ?? this.platformNameSnapshot,
      modelSnapshot: modelSnapshot ?? this.modelSnapshot,
      thoughts: thoughts ?? this.thoughts,
      attachments: attachments ?? this.attachments,
      toolTraces: toolTraces ?? this.toolTraces,
      revisions: revisions ?? this.revisions,
      activeRevisionIndex: activeRevisionIndex ?? this.activeRevisionIndex,
      error: clearError ? null : (error ?? this.error),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'turnId': turnId,
        'content': content,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'platformUid': platformUid,
        'platformNameSnapshot': platformNameSnapshot,
        'modelSnapshot': modelSnapshot,
        'thoughts': thoughts,
        'attachments': attachments.map((a) => a.toJson()).toList(),
        'toolTraces': toolTraces.map((t) => t.toJson()).toList(),
        'revisions': revisions.map((r) => r.toJson()).toList(),
        'activeRevisionIndex': activeRevisionIndex,
        'error': error,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      turnId: json['turnId'] as String? ?? json['id'] as String,
      content: json['content'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (json['createdAt'] as num?)?.toInt() ?? 0,
      ),
      platformUid: json['platformUid'] as String?,
      platformNameSnapshot: json['platformNameSnapshot'] as String?,
      modelSnapshot: json['modelSnapshot'] as String?,
      thoughts: json['thoughts'] as String? ?? '',
      attachments: (json['attachments'] as List<dynamic>?)
              ?.map((e) => ChatAttachment.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      toolTraces: (json['toolTraces'] as List<dynamic>?)
              ?.map((e) => ToolTraceItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      revisions: (json['revisions'] as List<dynamic>?)
              ?.map((e) => AssistantRevision.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      activeRevisionIndex: (json['activeRevisionIndex'] as num?)?.toInt() ?? -1,
      error: json['error'] as String?,
    );
  }
}

/// A conversation room that can target one or multiple AI platforms simultaneously.
class ChatRoom {
  const ChatRoom({
    required this.id,
    required this.title,
    required this.platformUids,
    required this.messages,
    required this.createdAt,
    required this.updatedAt,
    this.thinkingEffortOverride,
    this.pinned = false,
  });

  final String id;
  final String title;
  final List<String> platformUids;
  final List<ChatMessage> messages;
  final DateTime createdAt;
  final DateTime updatedAt;
  final ThinkingEffort? thinkingEffortOverride;
  final bool pinned;

  ChatRoom copyWith({
    String? id,
    String? title,
    List<String>? platformUids,
    List<ChatMessage>? messages,
    DateTime? createdAt,
    DateTime? updatedAt,
    ThinkingEffort? thinkingEffortOverride,
    bool clearThinkingEffort = false,
    bool? pinned,
  }) {
    return ChatRoom(
      id: id ?? this.id,
      title: title ?? this.title,
      platformUids: platformUids ?? this.platformUids,
      messages: messages ?? this.messages,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      thinkingEffortOverride: clearThinkingEffort
          ? null
          : (thinkingEffortOverride ?? this.thinkingEffortOverride),
      pinned: pinned ?? this.pinned,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'platformUids': platformUids,
        'messages': messages.map((m) => m.toJson()).toList(),
        'createdAt': createdAt.millisecondsSinceEpoch,
        'updatedAt': updatedAt.millisecondsSinceEpoch,
        'thinkingEffortOverride': thinkingEffortOverride?.storageValue,
        'pinned': pinned,
      };

  factory ChatRoom.fromJson(Map<String, dynamic> json) {
    return ChatRoom(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'New Chat',
      platformUids: (json['platformUids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      messages: (json['messages'] as List<dynamic>?)
              ?.map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (json['createdAt'] as num?)?.toInt() ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (json['updatedAt'] as num?)?.toInt() ?? 0,
      ),
      thinkingEffortOverride: ThinkingEffort.fromStorageOrNull(
        json['thinkingEffortOverride'] as String?,
      ),
      pinned: json['pinned'] as bool? ?? false,
    );
  }
}
