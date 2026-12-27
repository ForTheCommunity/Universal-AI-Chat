import 'provider_type.dart';
import 'thinking_effort.dart';

/// User-defined AI platform profile that can participate in chats.
class AiPlatform {
  const AiPlatform({
    required this.uid,
    required this.name,
    required this.providerType,
    required this.apiUrl,
    required this.model,
    this.apiKey = '',
    this.enabled = true,
    this.temperature,
    this.topP,
    this.maxTokens,
    this.systemPrompt = '',
    this.stream = true,
    this.reasoning = false,
    this.thinkingEffort = ThinkingEffort.defaultEffort,
    this.timeoutSeconds = 60,
    this.enableCurrentDateTool = true,
    this.enableReadUrlTool = true,
  });

  final String uid;
  final String name;
  final ProviderType providerType;
  final String apiUrl;
  final String apiKey;
  final String model;
  final bool enabled;
  final double? temperature;
  final double? topP;
  final int? maxTokens;
  final String systemPrompt;
  final bool stream;
  final bool reasoning;
  final ThinkingEffort thinkingEffort;
  final int timeoutSeconds;

  /// Optional built-in tools assigned to this profile.
  final bool enableCurrentDateTool;
  final bool enableReadUrlTool;

  bool get hasAnyTools => enableCurrentDateTool || enableReadUrlTool;

  AiPlatform copyWith({
    String? uid,
    String? name,
    ProviderType? providerType,
    String? apiUrl,
    String? apiKey,
    String? model,
    bool? enabled,
    double? temperature,
    bool clearTemperature = false,
    double? topP,
    bool clearTopP = false,
    int? maxTokens,
    bool clearMaxTokens = false,
    String? systemPrompt,
    bool? stream,
    bool? reasoning,
    ThinkingEffort? thinkingEffort,
    int? timeoutSeconds,
    bool? enableCurrentDateTool,
    bool? enableReadUrlTool,
  }) {
    return AiPlatform(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      providerType: providerType ?? this.providerType,
      apiUrl: apiUrl ?? this.apiUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      enabled: enabled ?? this.enabled,
      temperature: clearTemperature ? null : (temperature ?? this.temperature),
      topP: clearTopP ? null : (topP ?? this.topP),
      maxTokens: clearMaxTokens ? null : (maxTokens ?? this.maxTokens),
      systemPrompt: systemPrompt ?? this.systemPrompt,
      stream: stream ?? this.stream,
      reasoning: reasoning ?? this.reasoning,
      thinkingEffort: thinkingEffort ?? this.thinkingEffort,
      timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
      enableCurrentDateTool:
          enableCurrentDateTool ?? this.enableCurrentDateTool,
      enableReadUrlTool: enableReadUrlTool ?? this.enableReadUrlTool,
    );
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'name': name,
        'providerType': providerType.storageValue,
        'apiUrl': apiUrl,
        'apiKey': apiKey,
        'model': model,
        'enabled': enabled,
        'temperature': temperature,
        'topP': topP,
        'maxTokens': maxTokens,
        'systemPrompt': systemPrompt,
        'stream': stream,
        'reasoning': reasoning,
        'thinkingEffort': thinkingEffort.storageValue,
        'timeoutSeconds': timeoutSeconds,
        'enableCurrentDateTool': enableCurrentDateTool,
        'enableReadUrlTool': enableReadUrlTool,
      };

  factory AiPlatform.fromJson(Map<String, dynamic> json) {
    return AiPlatform(
      uid: json['uid'] as String,
      name: json['name'] as String? ?? 'Unnamed Platform',
      providerType: ProviderType.fromStorage(json['providerType'] as String?),
      apiUrl: json['apiUrl'] as String? ?? '',
      apiKey: json['apiKey'] as String? ?? '',
      model: json['model'] as String? ?? '',
      enabled: json['enabled'] as bool? ?? true,
      temperature: (json['temperature'] as num?)?.toDouble(),
      topP: (json['topP'] as num?)?.toDouble(),
      maxTokens: (json['maxTokens'] as num?)?.toInt(),
      systemPrompt: json['systemPrompt'] as String? ?? '',
      stream: json['stream'] as bool? ?? true,
      reasoning: json['reasoning'] as bool? ?? false,
      thinkingEffort:
          ThinkingEffort.fromStorage(json['thinkingEffort'] as String?),
      timeoutSeconds: (json['timeoutSeconds'] as num?)?.toInt() ?? 60,
      enableCurrentDateTool: json['enableCurrentDateTool'] as bool? ?? true,
      enableReadUrlTool: json['enableReadUrlTool'] as bool? ?? true,
    );
  }
}
