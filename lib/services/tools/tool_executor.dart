import 'dart:convert';

import '../../models/ai_platform.dart';
import '../providers/provider_client.dart';
import 'agent_tool.dart';

class ResolvedTool {
  const ResolvedTool({
    required this.definition,
    required this.execute,
  });

  final ToolDefinition definition;
  final Future<String> Function(Map<String, dynamic> args) execute;
}

/// Resolves and executes built-in tools assigned to an [AiPlatform].
class ToolExecutor {
  Map<String, ResolvedTool> resolveForPlatform(AiPlatform platform) {
    final map = <String, ResolvedTool>{};

    if (platform.enableCurrentDateTool) {
      map[BuiltInTools.currentDateTimeDef.name] = ResolvedTool(
        definition: BuiltInTools.currentDateTimeDef,
        execute: (_) async => BuiltInTools.runCurrentDateTime(),
      );
    }

    if (platform.enableReadUrlTool) {
      map[BuiltInTools.readUrlDef.name] = ResolvedTool(
        definition: BuiltInTools.readUrlDef,
        execute: (args) =>
            BuiltInTools.runReadUrl(args['url']?.toString() ?? ''),
      );
      map[BuiltInTools.webSearchDef.name] = ResolvedTool(
        definition: BuiltInTools.webSearchDef,
        execute: (args) => BuiltInTools.runWebSearch(
          args['query']?.toString() ?? '',
          maxResults: (args['max_results'] as num?)?.toInt() ?? 6,
        ),
      );
    }

    return map;
  }

  Future<({String output, bool isError, int durationMs})> executeCall({
    required Map<String, ResolvedTool> resolvedTools,
    required RequestedToolCall call,
  }) async {
    final sw = Stopwatch()..start();
    final tool = resolvedTools[call.name];
    if (tool == null) {
      sw.stop();
      return (
        output: 'Tool "${call.name}" is not assigned to this profile.',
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
          .timeout(const Duration(seconds: 60));
      sw.stop();
      final bounded = result.length > BuiltInTools.maxOutputChars
          ? '${result.substring(0, BuiltInTools.maxOutputChars)}\n...[truncated]'
          : result;
      return (
        output: bounded,
        isError: false,
        durationMs: sw.elapsedMilliseconds,
      );
    } catch (e) {
      sw.stop();
      return (
        output: 'Tool error: $e',
        isError: true,
        durationMs: sw.elapsedMilliseconds,
      );
    }
  }
}
