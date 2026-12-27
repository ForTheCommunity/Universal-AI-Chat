import 'dart:convert';

import '../../models/ai_platform.dart';
import '../../models/chat_attachment.dart';
import '../../models/provider_type.dart';
import '../providers/provider_client.dart';
import 'agent_tool.dart';

class ToolRunOutput {
  const ToolRunOutput({
    required this.text,
    this.attachment,
  });

  final String text;
  final ChatAttachment? attachment;
}

class ResolvedTool {
  const ResolvedTool({
    required this.definition,
    required this.execute,
  });

  final ToolDefinition definition;
  final Future<ToolRunOutput> Function(Map<String, dynamic> args) execute;
}

/// Resolves and executes built-in tools assigned to an [AiPlatform].
class ToolExecutor {
  Map<String, ResolvedTool> resolveForPlatform(AiPlatform platform) {
    final map = <String, ResolvedTool>{};

    if (platform.enableCurrentDateTool) {
      map[BuiltInTools.currentDateTimeDef.name] = ResolvedTool(
        definition: BuiltInTools.currentDateTimeDef,
        execute: (_) async =>
            ToolRunOutput(text: BuiltInTools.runCurrentDateTime()),
      );
    }

    if (platform.enableReadUrlTool) {
      map[BuiltInTools.readUrlDef.name] = ResolvedTool(
        definition: BuiltInTools.readUrlDef,
        execute: (args) async => ToolRunOutput(
          text: await BuiltInTools.runReadUrl(args['url']?.toString() ?? ''),
        ),
      );
      map[BuiltInTools.webSearchDef.name] = ResolvedTool(
        definition: BuiltInTools.webSearchDef,
        execute: (args) async => ToolRunOutput(
          text: await BuiltInTools.runWebSearch(
            args['query']?.toString() ?? '',
            maxResults: (args['max_results'] as num?)?.toInt() ?? 6,
          ),
        ),
      );
    }

    // Automatically expose `generate_image` for Gemini & OpenAI chat models so
    // users can ask for images in normal chats without manually switching models.
    final supportsAutoImageGen =
        (platform.providerType == ProviderType.gemini &&
                !platform.model.toLowerCase().contains('image')) ||
            platform.providerType == ProviderType.openai;
    if (supportsAutoImageGen) {
      map[BuiltInTools.generateImageDef.name] = ResolvedTool(
        definition: BuiltInTools.generateImageDef,
        execute: (args) async {
          final generated = await BuiltInTools.runGenerateImage(
            platform: platform,
            prompt: args['prompt']?.toString() ?? '',
          );
          return ToolRunOutput(
            text: generated.summary,
            attachment: generated.attachment,
          );
        },
      );
    }

    return map;
  }

  Future<
      ({
        String output,
        ChatAttachment? attachment,
        bool isError,
        int durationMs,
      })> executeCall({
    required Map<String, ResolvedTool> resolvedTools,
    required RequestedToolCall call,
  }) async {
    final sw = Stopwatch()..start();
    final tool = resolvedTools[call.name];
    if (tool == null) {
      sw.stop();
      return (
        output: 'Tool "${call.name}" is not assigned to this profile.',
        attachment: null,
        isError: true,
        durationMs: sw.elapsedMilliseconds,
      );
    }

    Map<String, dynamic> args;
    try {
      final decoded = jsonDecode(call.argumentsJson);
      args = decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      args = const {};
    }

    try {
      final result = await tool
          .execute(args)
          .timeout(const Duration(seconds: 65));
      sw.stop();
      final bounded = result.text.length > BuiltInTools.maxOutputChars
          ? '${result.text.substring(0, BuiltInTools.maxOutputChars)}\n...[truncated]'
          : result.text;
      return (
        output: bounded,
        attachment: result.attachment,
        isError: false,
        durationMs: sw.elapsedMilliseconds,
      );
    } catch (e) {
      sw.stop();
      return (
        output: 'Tool error: $e',
        attachment: null,
        isError: true,
        durationMs: sw.elapsedMilliseconds,
      );
    }
  }
}
