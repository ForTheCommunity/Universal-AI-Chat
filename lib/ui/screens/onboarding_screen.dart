import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../bloc/app_bloc.dart';
import '../../bloc/app_event.dart';
import '../../models/ai_platform.dart';
import '../../models/provider_type.dart';
import '../widgets/platform_avatar.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  ProviderType _selectedType = ProviderType.openai;
  late final TextEditingController _nameController;
  late final TextEditingController _urlController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _modelController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _selectedType.displayName);
    _urlController = TextEditingController(text: _selectedType.defaultBaseUrl);
    _apiKeyController = TextEditingController();
    _modelController = TextEditingController(text: _selectedType.defaultModel);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  void _selectType(ProviderType type) {
    setState(() {
      _selectedType = type;
      _nameController.text = type.displayName;
      _urlController.text = type.defaultBaseUrl;
      _modelController.text = type.defaultModel;
    });
  }

  void _saveAndStart() {
    final model = _modelController.text.trim();
    if (model.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a model name.')),
      );
      return;
    }
    final platform = AiPlatform(
      uid: const Uuid().v4(),
      name: _nameController.text.trim().isEmpty
          ? _selectedType.displayName
          : _nameController.text.trim(),
      providerType: _selectedType,
      apiUrl: _urlController.text.trim().isEmpty
          ? _selectedType.defaultBaseUrl
          : _urlController.text.trim(),
      apiKey: _apiKeyController.text.trim(),
      model: model,
    );
    final bloc = context.read<AppBloc>();
    bloc
      ..add(AppEvent.platformAdded(platform))
      ..add(AppEvent.chatCreated(platformUids: [platform.uid]))
      ..add(const AppEvent.onboardingCompleted());
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.forum_rounded,
                          color: scheme.onPrimaryContainer,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Universal AI Chat',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              'Compare multiple AI models side-by-side with optional built-in tools.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    '1. Choose your first AI provider',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final type in ProviderType.values)
                        ChoiceChip(
                          avatar: PlatformAvatar(providerType: type, size: 22),
                          label: Text(type.displayName),
                          selected: _selectedType == type,
                          onSelected: (_) => _selectType(type),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Profile Name',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _urlController,
                            decoration: const InputDecoration(
                              labelText: 'API Base URL',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _apiKeyController,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: _selectedType.requiresApiKey
                                  ? 'API Key'
                                  : 'API Key (Optional for local servers)',
                              hintText: _selectedType.requiresApiKey
                                  ? 'sk-...'
                                  : 'Leave blank for Ollama / LM Studio',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _modelController,
                            decoration: const InputDecoration(
                              labelText: 'Model ID',
                            ),
                          ),
                          if (_selectedType.suggestedModels.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final m in _selectedType.suggestedModels)
                                  ActionChip(
                                    label: Text(
                                      m,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    onPressed: () => _modelController.text = m,
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => context
                            .read<AppBloc>()
                            .add(const AppEvent.onboardingCompleted()),
                        child: const Text('Skip for now'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _saveAndStart,
                        icon: const Icon(Icons.rocket_launch_rounded, size: 18),
                        label: const Text('Start Chatting'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
