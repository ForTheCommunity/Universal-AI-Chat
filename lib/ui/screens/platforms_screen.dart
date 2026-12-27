import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../bloc/app_bloc.dart';
import '../../bloc/app_event.dart';
import '../../bloc/app_state.dart';
import '../../models/ai_platform.dart';
import '../../models/provider_type.dart';
import '../../models/thinking_effort.dart';
import '../widgets/platform_avatar.dart';

class PlatformsScreen extends StatelessWidget {
  const PlatformsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppBloc, AppState>(
      builder: (context, state) {
        final bloc = context.read<AppBloc>();
        final platforms = state.platforms;
        return Scaffold(
          appBar: AppBar(
            title: const Text('AI Platforms'),
            actions: [
              FilledButton.icon(
                onPressed: () => _openEditor(context, bloc, null),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Platform'),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: platforms.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.hub_outlined,
                          size: 56,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No AI platforms configured yet',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add OpenAI, Claude, Gemini, Groq, Ollama, or any OpenAI-compatible endpoint.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => _openEditor(context, bloc, null),
                          icon: const Icon(Icons.add),
                          label: const Text('Add Your First Platform'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: platforms.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final p = platforms[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                PlatformAvatar(
                                  providerType: p.providerType,
                                  size: 36,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      Text(
                                        '${p.providerType.displayName} • ${p.model}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontFamily: 'monospace',
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: p.enabled,
                                  onChanged: (v) => bloc.add(
                                    AppEvent.platformUpdated(
                                      p.copyWith(enabled: v),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (p.stream)
                                  const Chip(
                                    label: Text('Streaming'),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                if (p.reasoning)
                                  Chip(
                                    label: Text(
                                      'Reasoning: ${p.thinkingEffort.label}',
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: () =>
                                      _openEditor(context, bloc, p),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Edit'),
                                ),
                                TextButton.icon(
                                  onPressed: () =>
                                      _confirmDelete(context, bloc, p),
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  label: Text(
                                    'Delete',
                                    style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.error,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    AppBloc bloc,
    AiPlatform? existing,
  ) async {
    final result = await showDialog<AiPlatform>(
      context: context,
      builder: (_) => _PlatformEditorDialog(
        bloc: bloc,
        existing: existing,
      ),
    );
    if (result == null) return;
    if (existing == null) {
      bloc.add(AppEvent.platformAdded(result));
    } else {
      bloc.add(AppEvent.platformUpdated(result));
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AppBloc bloc,
    AiPlatform platform,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Platform?'),
        content: Text(
          'Remove "${platform.name}"? Past chat messages from this profile will remain readable.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      bloc.add(AppEvent.platformDeleted(platform.uid));
    }
  }
}

class _PlatformEditorDialog extends StatefulWidget {
  const _PlatformEditorDialog({
    required this.bloc,
    this.existing,
  });

  final AppBloc bloc;
  final AiPlatform? existing;

  @override
  State<_PlatformEditorDialog> createState() => _PlatformEditorDialogState();
}

class _PlatformEditorDialogState extends State<_PlatformEditorDialog> {
  late ProviderType _providerType;
  late TextEditingController _nameCtrl;
  late TextEditingController _urlCtrl;
  late TextEditingController _keyCtrl;
  late TextEditingController _modelCtrl;
  late TextEditingController _sysPromptCtrl;
  late TextEditingController _tempCtrl;
  late TextEditingController _topPCtrl;
  late TextEditingController _maxTokensCtrl;
  late bool _stream;
  late bool _reasoning;
  late ThinkingEffort _effort;
  bool _fetchingModels = false;
  List<String> _fetchedModels = [];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _providerType = e?.providerType ?? ProviderType.openai;
    _nameCtrl = TextEditingController(
      text: e?.name ?? _providerType.displayName,
    );
    _urlCtrl = TextEditingController(
      text: e?.apiUrl ?? _providerType.defaultBaseUrl,
    );
    _keyCtrl = TextEditingController(text: e?.apiKey ?? '');
    _modelCtrl = TextEditingController(
      text: e?.model ?? _providerType.defaultModel,
    );
    _sysPromptCtrl = TextEditingController(text: e?.systemPrompt ?? '');
    _tempCtrl = TextEditingController(
      text: e?.temperature?.toString() ?? '',
    );
    _topPCtrl = TextEditingController(text: e?.topP?.toString() ?? '');
    _maxTokensCtrl = TextEditingController(
      text: e?.maxTokens?.toString() ?? '',
    );
    _stream = e?.stream ?? true;
    _reasoning = e?.reasoning ?? false;
    _effort = e?.thinkingEffort ?? ThinkingEffort.defaultEffort;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _modelCtrl.dispose();
    _sysPromptCtrl.dispose();
    _tempCtrl.dispose();
    _topPCtrl.dispose();
    _maxTokensCtrl.dispose();
    super.dispose();
  }

  AiPlatform _buildDraft() {
    final existing = widget.existing;
    return AiPlatform(
      uid: existing?.uid ?? const Uuid().v4(),
      name: _nameCtrl.text.trim().isEmpty
          ? _providerType.displayName
          : _nameCtrl.text.trim(),
      providerType: _providerType,
      apiUrl: _urlCtrl.text.trim().isEmpty
          ? _providerType.defaultBaseUrl
          : _urlCtrl.text.trim(),
      apiKey: _keyCtrl.text.trim(),
      model: _modelCtrl.text.trim(),
      enabled: existing?.enabled ?? true,
      temperature: double.tryParse(_tempCtrl.text.trim()),
      topP: double.tryParse(_topPCtrl.text.trim()),
      maxTokens: int.tryParse(_maxTokensCtrl.text.trim()),
      systemPrompt: _sysPromptCtrl.text.trim(),
      stream: _stream,
      reasoning: _reasoning,
      thinkingEffort: _effort,
      enableCurrentDateTool: existing?.enableCurrentDateTool ?? true,
      enableReadUrlTool: existing?.enableReadUrlTool ?? true,
    );
  }

  Future<void> _fetchModels() async {
    setState(() => _fetchingModels = true);
    try {
      final models = await widget.bloc.fetchModelsForPlatform(_buildDraft());
      if (!mounted) return;
      setState(() => _fetchedModels = models);
      if (models.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No models returned by endpoint.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to fetch models: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _fetchingModels = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _fetchedModels.isNotEmpty
        ? _fetchedModels.take(16).toList()
        : _providerType.suggestedModels;

    return AlertDialog(
      title: Text(widget.existing == null ? 'Add AI Platform' : 'Edit Platform'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<ProviderType>(
                initialValue: _providerType,
                decoration:
                    const InputDecoration(labelText: 'Provider Protocol'),
                items: [
                  for (final t in ProviderType.values)
                    DropdownMenuItem(value: t, child: Text(t.displayName)),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _providerType = v;
                    if (widget.existing == null) {
                      _nameCtrl.text = v.displayName;
                      _urlCtrl.text = v.defaultBaseUrl;
                      _modelCtrl.text = v.defaultModel;
                      _fetchedModels = [];
                    }
                  });
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Profile Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _urlCtrl,
                decoration: const InputDecoration(labelText: 'API Base URL'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _keyCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: _providerType.requiresApiKey
                      ? 'API Key'
                      : 'API Key (Optional)',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _modelCtrl,
                      decoration: const InputDecoration(labelText: 'Model ID'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _fetchingModels ? null : _fetchModels,
                    child: _fetchingModels
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Fetch'),
                  ),
                ],
              ),
              if (suggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final m in suggestions)
                      ActionChip(
                        label: Text(m, style: const TextStyle(fontSize: 11.5)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _modelCtrl.text = m,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _sysPromptCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'System Prompt (Optional)',
                  hintText: 'You are a helpful, concise assistant…',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tempCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Temp',
                        hintText: '0.7',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _topPCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Top P',
                        hintText: '0.95',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _maxTokensCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Max Tokens',
                        hintText: '4096',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Stream responses'),
                value: _stream,
                onChanged: (v) => setState(() => _stream = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable reasoning / extended thinking'),
                value: _reasoning,
                onChanged: (v) => setState(() => _reasoning = v),
              ),
              if (_reasoning)
                DropdownButtonFormField<ThinkingEffort>(
                  initialValue: _effort,
                  decoration: const InputDecoration(
                    labelText: 'Default Thinking Effort',
                  ),
                  items: [
                    for (final eff in ThinkingEffort.values)
                      DropdownMenuItem(value: eff, child: Text(eff.label)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _effort = v);
                  },
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_modelCtrl.text.trim().isEmpty) return;
            Navigator.pop(context, _buildDraft());
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
