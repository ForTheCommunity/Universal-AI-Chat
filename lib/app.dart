import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'bloc/app_bloc.dart';
import 'bloc/app_event.dart';
import 'bloc/app_state.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/screens/pin_lock_screen.dart';
import 'ui/screens/workspace_shell.dart';

class UniversalAiChatApp extends StatelessWidget {
  const UniversalAiChatApp({super.key, this.bloc});

  /// Optional pre-constructed [AppBloc] for testing or custom DI.
  final AppBloc? bloc;

  @override
  Widget build(BuildContext context) {
    final child = BlocBuilder<AppBloc, AppState>(
      builder: (context, state) {
        final settings = state.settings;
        final Widget home = switch (state.vaultStatus) {
          VaultStatus.loading => const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          VaultStatus.needsSetup => const PinLockScreen(isSetupMode: true),
          VaultStatus.locked => const PinLockScreen(isSetupMode: false),
          VaultStatus.unlocked => !state.initialized
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                )
              : (!settings.hasCompletedOnboarding && state.platforms.isEmpty)
                  ? const OnboardingScreen()
                  : const WorkspaceShell(),
        };

        final activeTheme = settings.appTheme;
        return MaterialApp(
          title: 'Universal AI Chat',
          debugShowCheckedModeBanner: false,
          theme: activeTheme.toThemeData(),
          home: home,
        );
      },
    );

    if (bloc != null) {
      return BlocProvider<AppBloc>.value(
        value: bloc!..add(const AppEvent.started()),
        child: child,
      );
    }

    return BlocProvider<AppBloc>(
      create: (_) => AppBloc()..add(const AppEvent.started()),
      child: child,
    );
  }
}
