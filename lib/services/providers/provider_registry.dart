import '../../models/ai_platform.dart';
import '../../models/provider_type.dart';
import 'anthropic_client.dart';
import 'gemini_client.dart';
import 'openai_client.dart';
import 'provider_client.dart';

/// Dispatches an [AiPlatform] to its corresponding [ProviderClient].
class ProviderRegistry {
  ProviderRegistry({
    OpenAiCompatibleClient? openAiClient,
    AnthropicClient? anthropicClient,
    GeminiClient? geminiClient,
  })  : _openAi = openAiClient ?? OpenAiCompatibleClient(),
        _anthropic = anthropicClient ?? AnthropicClient(),
        _gemini = geminiClient ?? GeminiClient();

  final OpenAiCompatibleClient _openAi;
  final AnthropicClient _anthropic;
  final GeminiClient _gemini;

  ProviderClient clientFor(AiPlatform platform) {
    return switch (platform.providerType) {
      ProviderType.anthropic => _anthropic,
      ProviderType.gemini => _gemini,
      ProviderType.openai ||
      ProviderType.groq ||
      ProviderType.mistral ||
      ProviderType.openrouter ||
      ProviderType.ollama ||
      ProviderType.custom =>
        _openAi,
    };
  }
}
