enum ToolTraceStatus {
  running('running'),
  completed('completed'),
  failed('failed');

  const ToolTraceStatus(this.storageValue);
  final String storageValue;

  static ToolTraceStatus fromStorage(String? value) {
    return ToolTraceStatus.values.firstWhere(
      (s) => s.storageValue == value,
      orElse: () => ToolTraceStatus.completed,
    );
  }
}

/// Recorded tool call inside an assistant message.
class ToolTraceItem {
  const ToolTraceItem({
    required this.id,
    required this.toolName,
    required this.argumentsJson,
    this.output = '',
    this.status = ToolTraceStatus.running,
    this.durationMs = 0,
    this.sourceLabel = 'Built-in',
  });

  final String id;
  final String toolName;
  final String argumentsJson;
  final String output;
  final ToolTraceStatus status;
  final int durationMs;
  final String sourceLabel;

  ToolTraceItem copyWith({
    String? output,
    ToolTraceStatus? status,
    int? durationMs,
  }) {
    return ToolTraceItem(
      id: id,
      toolName: toolName,
      argumentsJson: argumentsJson,
      output: output ?? this.output,
      status: status ?? this.status,
      durationMs: durationMs ?? this.durationMs,
      sourceLabel: sourceLabel,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'toolName': toolName,
        'argumentsJson': argumentsJson,
        'output': output,
        'status': status.storageValue,
        'durationMs': durationMs,
        'sourceLabel': sourceLabel,
      };

  factory ToolTraceItem.fromJson(Map<String, dynamic> json) {
    return ToolTraceItem(
      id: json['id'] as String? ?? '',
      toolName: json['toolName'] as String? ?? '',
      argumentsJson: json['argumentsJson'] as String? ?? '{}',
      output: json['output'] as String? ?? '',
      status: ToolTraceStatus.fromStorage(json['status'] as String?),
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      sourceLabel: json['sourceLabel'] as String? ?? 'Built-in',
    );
  }
}
