import '../../models/ai_platform.dart';
import '../../models/chat_attachment.dart';
import '../../models/thinking_effort.dart';

/// Tool schema passed to LLM providers for native function/tool calling.
class ToolDefinition {
  const ToolDefinition({
    required this.name,
    required this.description,
    required this.parametersSchema,
    required this.sourceLabel,
  });

  final String name;
  final String description;
  final Map<String, dynamic> parametersSchema;
  final String sourceLabel;
}

/// A tool call requested by the model during a turn.
class RequestedToolCall {
  const RequestedToolCall({
    required this.id,
    required this.name,
    required this.argumentsJson,
    this.thoughtSignature,
  });

  final String id;
  final String name;
  final String argumentsJson;

  /// Opaque signature returned by Gemini thinking models alongside a
  /// `functionCall` part; must be echoed back on the follow-up tool round.
  final String? thoughtSignature;
}

/// Wire-level conversation item for multi-turn + multi-round agent execution.
sealed class WireMessage {
  const WireMessage();
}

class WireUserMessage extends WireMessage {
  const WireUserMessage({
    required this.text,
    this.attachments = const [],
  });

  final String text;
  final List<ChatAttachment> attachments;
}

class WireAssistantMessage extends WireMessage {
  const WireAssistantMessage({
    required this.text,
    this.toolCalls = const [],
  });

  final String text;
  final List<RequestedToolCall> toolCalls;
}

class WireToolResultMessage extends WireMessage {
  const WireToolResultMessage({
    required this.toolCallId,
    required this.toolName,
    required this.output,
    this.isError = false,
  });

  final String toolCallId;
  final String toolName;
  final String output;
  final bool isError;
}

/// Streaming events emitted by any [ProviderClient].
sealed class ProviderStreamEvent {
  const ProviderStreamEvent();
}

class TextDeltaEvent extends ProviderStreamEvent {
  const TextDeltaEvent(this.text);
  final String text;
}

class ThinkingDeltaEvent extends ProviderStreamEvent {
  const ThinkingDeltaEvent(this.text);
  final String text;
}

class ToolCallsEvent extends ProviderStreamEvent {
  const ToolCallsEvent(this.toolCalls);
  final List<RequestedToolCall> toolCalls;
}

class GeneratedAttachmentEvent extends ProviderStreamEvent {
  const GeneratedAttachmentEvent(this.attachment);
  final ChatAttachment attachment;
}

class StreamDoneEvent extends ProviderStreamEvent {
  const StreamDoneEvent();
}

class StreamErrorEvent extends ProviderStreamEvent {
  const StreamErrorEvent(this.message, {this.isToolUnsupported = false});
  final String message;
  final bool isToolUnsupported;
}

/// Cancellation token shared across a single platform run.
class RunCancellationToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final cb in List<void Function()>.from(_listeners)) {
      try {
        cb();
      } catch (_) {}
    }
    _listeners.clear();
  }

  void addListener(void Function() listener) {
    if (_cancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }
}

/// Abstract contract implemented by OpenAI-compatible, Anthropic, and Gemini clients.
abstract class ProviderClient {
  Stream<ProviderStreamEvent> streamChat({
    required AiPlatform platform,
    required List<WireMessage> messages,
    required ThinkingEffort effectiveEffort,
    List<ToolDefinition> tools = const [],
    RunCancellationToken? cancellationToken,
  });

  Future<List<String>> fetchModels(AiPlatform platform);
}

/// Helper to normalize base URLs without trailing slashes.
String normalizeBaseUrl(String rawUrl, String fallback) {
  final trimmed = rawUrl.trim();
  final base = trimmed.isEmpty ? fallback : trimmed;
  return base.endsWith('/') ? base.substring(0, base.length - 1) : base;
}
