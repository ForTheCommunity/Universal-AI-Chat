import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../bloc/app_bloc.dart';
import '../../bloc/app_event.dart';
import '../../bloc/app_state.dart';
import 'platforms_screen.dart';
import 'themes_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppBloc, AppState>(
      builder: (context, state) {
        final bloc = context.read<AppBloc>();
        final s = state.settings;
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Providers & Agents',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.hub_outlined),
                  title: const Text('AI Platforms'),
                  subtitle: Text(
                    '${state.platforms.length} profile(s) configured',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const PlatformsScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Appearance',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Themes'),
                  subtitle: Text(
                    '${s.appTheme.themeName} — ${s.appTheme.themeDescription}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const ThemesScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Chat Experience',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title:
                          const Text('Side-by-side comparison on wide screens'),
                      subtitle: const Text(
                        'Compare multiple models in columns when space permits',
                      ),
                      value: s.preferSideBySide,
                      onChanged: (v) => bloc.add(
                        AppEvent.settingsUpdated(
                          s.copyWith(preferSideBySide: v),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('Enter to send (Desktop / Web)'),
                      subtitle: const Text('Use Shift+Enter for a new line'),
                      value: s.enterToSend,
                      onChanged: (v) => bloc.add(
                        AppEvent.settingsUpdated(s.copyWith(enterToSend: v)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Security & Local Files',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    if (state.pinProtectionEnabled) ...[
                      ListTile(
                        leading: const Icon(Icons.pin_outlined),
                        title: const Text('Change Vault PIN'),
                        subtitle: const Text(
                          'Re-encrypts credentials.enc with a new PIN',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showChangePinDialog(context, bloc),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.lock_outline_rounded),
                        title: const Text('Lock Vault Now'),
                        subtitle: const Text(
                          'Clears decrypted API keys from memory until PIN is entered',
                        ),
                        onTap: () {
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst);
                          bloc.add(const AppEvent.vaultLocked());
                        },
                      ),
                    ],
                    if (state.dataDirectoryPath.isNotEmpty) ...[
                      if (state.pinProtectionEnabled) const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.folder_outlined),
                        title: const Text('Local Storage Directory'),
                        subtitle: Text(
                          state.pinProtectionEnabled
                              ? '${state.dataDirectoryPath}\n• credentials.enc (PIN-encrypted keys)\n• chats/<id>.md (per-chat Markdown files)'
                              : '${state.dataDirectoryPath}\n• credentials.json (app-private sandbox)\n• chats/<id>.md (per-chat Markdown files)',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: IconButton(
                          tooltip: 'Copy path',
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: state.dataDirectoryPath),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Data folder path copied'),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Data & Privacy',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.delete_sweep_outlined,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: const Text('Clear all chat history'),
                  subtitle: const Text(
                    'All conversations are stored locally on this device',
                  ),
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Clear All Chats?'),
                        content: const Text(
                          'This permanently deletes all local conversations. Your platform profiles are kept.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Clear All'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      bloc.add(const AppEvent.allChatsCleared());
                    }
                  },
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Text(
                  'Universal AI Chat • Cross-Platform Flutter Studio (Android 7+, iOS, Desktop, Web)',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showChangePinDialog(BuildContext context, AppBloc bloc) async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Change Vault PIN'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Current PIN'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New PIN (min 4 chars)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Confirm New PIN'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final newPin = newCtrl.text.trim();
                if (newPin.length < 4) {
                  setState(() => error = 'New PIN must be at least 4 characters.');
                  return;
                }
                if (newPin != confirmCtrl.text.trim()) {
                  setState(() => error = 'New PINs do not match.');
                  return;
                }
                try {
                  await bloc.changeVaultPin(
                    currentPin: currentCtrl.text.trim(),
                    newPin: newPin,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Vault PIN updated.')),
                    );
                  }
                } catch (e) {
                  setState(() => error = e.toString());
                }
              },
              child: const Text('Update PIN'),
            ),
          ],
        ),
      ),
    );

    currentCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }
}
