import 'package:material_ui/material_ui.dart';

/// Supported AI provider wire protocols and vendor presets.
enum ProviderType {
  openai(
    storageValue: 'openai',
    displayName: 'OpenAI',
    defaultBaseUrl: 'https://api.openai.com/v1',
    defaultModel: 'gpt-4o-mini',
    requiresApiKey: true,
    accentColor: Color(0xFF10A37F),
    icon: Icons.auto_awesome,
    suggestedModels: [
      'gpt-4o',
      'gpt-4o-mini',
      'gpt-4.1',
      'gpt-4.1-mini',
      'o3-mini',
      'o4-mini',
    ],
  ),
  anthropic(
    storageValue: 'anthropic',
    displayName: 'Anthropic Claude',
    defaultBaseUrl: 'https://api.anthropic.com/v1',
    defaultModel: 'claude-sonnet-4-20250514',
    requiresApiKey: true,
    accentColor: Color(0xFFD97757),
    icon: Icons.psychology_alt,
    suggestedModels: [
      'claude-sonnet-4-20250514',
      'claude-3-7-sonnet-20250219',
      'claude-3-5-haiku-20241022',
    ],
  ),
  gemini(
    storageValue: 'gemini',
    displayName: 'Google Gemini',
    defaultBaseUrl: 'https://generativelanguage.googleapis.com/v1beta',
    defaultModel: 'gemini-2.5-flash',
    requiresApiKey: true,
    accentColor: Color(0xFF4285F4),
    icon: Icons.diamond_outlined,
    suggestedModels: [
      'gemini-2.5-flash',
      'gemini-2.5-pro',
      'gemini-2.5-flash-image',
      'gemini-2.0-flash',
    ],
  ),
  groq(
    storageValue: 'groq',
    displayName: 'Groq',
    defaultBaseUrl: 'https://api.groq.com/openai/v1',
    defaultModel: 'llama-3.3-70b-versatile',
    requiresApiKey: true,
    accentColor: Color(0xFFF55036),
    icon: Icons.bolt,
    suggestedModels: [
      'llama-3.3-70b-versatile',
      'llama-3.1-8b-instant',
      'deepseek-r1-distill-llama-70b',
      'qwen-qwq-32b',
    ],
  ),
  mistral(
    storageValue: 'mistral',
    displayName: 'Mistral',
    defaultBaseUrl: 'https://api.mistral.ai/v1',
    defaultModel: 'mistral-large-latest',
    requiresApiKey: true,
    accentColor: Color(0xFFFF7000),
    icon: Icons.air,
    suggestedModels: [
      'mistral-large-latest',
      'mistral-small-latest',
      'codestral-latest',
    ],
  ),
  openrouter(
    storageValue: 'openrouter',
    displayName: 'OpenRouter',
    defaultBaseUrl: 'https://openrouter.ai/api/v1',
    defaultModel: 'openai/gpt-4o-mini',
    requiresApiKey: true,
    accentColor: Color(0xFF6366F1),
    icon: Icons.hub_outlined,
    suggestedModels: [
      'openai/gpt-4o-mini',
      'anthropic/claude-sonnet-4',
      'google/gemini-2.5-flash',
      'deepseek/deepseek-r1',
    ],
  ),
  ollama(
    storageValue: 'ollama',
    displayName: 'Ollama (Local)',
    defaultBaseUrl: 'http://localhost:11434/v1',
    defaultModel: 'llama3.2',
    requiresApiKey: false,
    accentColor: Color(0xFF0EA5E9),
    icon: Icons.memory,
    suggestedModels: [
      'llama3.2',
      'qwen2.5:7b',
      'deepseek-r1:8b',
      'gemma3:4b',
    ],
  ),
  custom(
    storageValue: 'custom',
    displayName: 'Custom OpenAI-Compatible',
    defaultBaseUrl: 'http://localhost:1234/v1',
    defaultModel: 'local-model',
    requiresApiKey: false,
    accentColor: Color(0xFF8B5CF6),
    icon: Icons.tune,
    suggestedModels: [],
  );

  const ProviderType({
    required this.storageValue,
    required this.displayName,
    required this.defaultBaseUrl,
    required this.defaultModel,
    required this.requiresApiKey,
    required this.accentColor,
    required this.icon,
    required this.suggestedModels,
  });

  final String storageValue;
  final String displayName;
  final String defaultBaseUrl;
  final String defaultModel;
  final bool requiresApiKey;
  final Color accentColor;
  final IconData icon;
  final List<String> suggestedModels;

  bool get isOpenAiCompatible =>
      this != ProviderType.anthropic && this != ProviderType.gemini;

  static ProviderType fromStorage(String? value) {
    return ProviderType.values.firstWhere(
      (t) => t.storageValue == value,
      orElse: () => ProviderType.openai,
    );
  }
}
