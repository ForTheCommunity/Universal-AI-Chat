import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../bloc/app_bloc.dart';
import '../../bloc/app_event.dart';
import '../../bloc/app_state.dart';
import 'chat_view.dart';
import 'platforms_screen.dart';
import 'settings_screen.dart';

/// Adaptive cross-platform workspace shell:
/// - Wide screens (>= 840px): persistent sidebar + multi-model chat arena.
/// - Compact screens (< 840px): drawer navigation + mobile-optimized chat view.
class WorkspaceShell extends StatefulWidget {
  const WorkspaceShell({super.key});

  @override
  State<WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends State<WorkspaceShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openPlatforms(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const PlatformsScreen()),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    return BlocBuilder<AppBloc, AppState>(
      builder: (context, state) {
        final bloc = context.read<AppBloc>();
        final sidebar = _Sidebar(
          state: state,
          searchCtrl: _searchCtrl,
          searchQuery: _searchQuery,
          onSearchChanged: (v) => setState(() => _searchQuery = v),
          onNewChat: () {
            bloc.add(const AppEvent.chatCreated());
            if (!isWide) _scaffoldKey.currentState?.closeDrawer();
          },
          onSelectChat: (id) {
            bloc.add(AppEvent.chatSelected(id));
            if (!isWide) _scaffoldKey.currentState?.closeDrawer();
          },
          onOpenPlatforms: () {
            if (!isWide) _scaffoldKey.currentState?.closeDrawer();
            _openPlatforms(context);
          },
          onOpenSettings: () {
            if (!isWide) _scaffoldKey.currentState?.closeDrawer();
            _openSettings(context);
          },
        );

        if (isWide) {
          return Scaffold(
            body: SafeArea(
              child: Row(
                children: [
                  SizedBox(width: 290, child: sidebar),
                  VerticalDivider(
                    width: 1,
                    color: Theme.of(context)
                        .colorScheme
                        .outlineVariant
                        .withValues(alpha: 0.6),
                  ),
                  Expanded(
                    child: ChatView(
                      onOpenPlatforms: () => _openPlatforms(context),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          key: _scaffoldKey,
          drawer: Drawer(width: 300, child: SafeArea(child: sidebar)),
          body: SafeArea(
            child: ChatView(
              onOpenPlatforms: () => _openPlatforms(context),
              leadingAction: IconButton(
                tooltip: 'Open chats & menu',
                icon: const Icon(Icons.menu_rounded),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.state,
    required this.searchCtrl,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onNewChat,
    required this.onSelectChat,
    required this.onOpenPlatforms,
    required this.onOpenSettings,
  });

  final AppState state;
  final TextEditingController searchCtrl;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onNewChat;
  final ValueChanged<String> onSelectChat;
  final VoidCallback onOpenPlatforms;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final query = searchQuery.trim().toLowerCase();
    final filtered = state.chats.where((c) {
      if (query.isEmpty) return true;
      return c.title.toLowerCase().contains(query) ||
          c.messages.any((m) => m.content.toLowerCase().contains(query));
    }).toList();
    final dateFmt = DateFormat('MMM d');

    return Material(
      color: scheme.surfaceContainerLowest,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                Icon(Icons.forum_rounded, color: scheme.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Universal AI',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: onNewChat,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 34),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: TextField(
              controller: searchCtrl,
              onChanged: onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search chats…',
                prefixIcon: const Icon(Icons.search, size: 18),
                isDense: true,
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () {
                          searchCtrl.clear();
                          onSearchChanged('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      query.isEmpty ? 'No chats yet' : 'No matching chats',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final chat = filtered[index];
                      final isSelected = chat.id == state.activeChatId;
                      final isStreaming = state.isChatStreaming(chat.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: ListTile(
                          selected: isSelected,
                          selectedTileColor:
                              scheme.primaryContainer.withValues(alpha: 0.45),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          dense: true,
                          leading: isStreaming
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: scheme.primary,
                                  ),
                                )
                              : Icon(
                                  chat.pinned
                                      ? Icons.push_pin_rounded
                                      : Icons.chat_bubble_outline_rounded,
                                  size: 18,
                                  color: chat.pinned
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                          title: Text(
                            chat.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          subtitle: Text(
                            '${chat.platformUids.length} model(s) • ${dateFmt.format(chat.updatedAt)}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          onTap: () => onSelectChat(chat.id),
                        ),
                      );
                    },
                  ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  leading: const Icon(Icons.hub_outlined, size: 20),
                  title: const Text('AI Platforms'),
                  trailing: Text(
                    '${state.enabledPlatforms.length}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  onTap: onOpenPlatforms,
                ),
                ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  leading: const Icon(Icons.settings_outlined, size: 20),
                  title: const Text('Settings'),
                  onTap: onOpenSettings,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
