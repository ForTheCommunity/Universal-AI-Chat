import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../bloc/app_bloc.dart';
import '../../bloc/app_event.dart';
import '../../bloc/app_state.dart';
import '../../themes/themes.dart';

/// Theme picker screen matching the Torrents Digger theme selector experience:
/// color palette preview swatches, descriptions, and animated active indicator.
class ThemesScreen extends StatelessWidget {
  const ThemesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppBloc, AppState>(
      builder: (context, state) {
        final currentTheme = state.settings.appTheme;
        final currentCode = currentTheme.themeCode;
        final disableAnimations = MediaQuery.disableAnimationsOf(context);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Themes'),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                itemCount: availableThemes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final theme = availableThemes[index];
                  final isSelected = currentCode == theme.themeCode;

                  return AnimatedContainer(
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: currentTheme.cardColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? currentTheme.activeThemeIconColor
                            : currentTheme.borderColor,
                        width: isSelected ? 1.8 : 1.0,
                      ),
                      boxShadow: [
                        if (isSelected)
                          BoxShadow(
                            color: currentTheme.activeThemeIconColor
                                .withValues(alpha: 0.16),
                            blurRadius: 12,
                            offset: const Offset(0, 2),
                          ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          if (!isSelected) {
                            context.read<AppBloc>().add(
                                  AppEvent.settingsUpdated(
                                    state.settings.copyWith(
                                      themeCode: theme.themeCode,
                                    ),
                                  ),
                                );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              // 3-bar theme palette preview swatch
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: theme.scaffoldColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.grey.withValues(alpha: 0.38),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _colorBar(theme.cardColor),
                                    const SizedBox(width: 3),
                                    _colorBar(theme.primaryColor),
                                    const SizedBox(width: 3),
                                    _colorBar(theme.successColor),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      theme.themeName,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: currentTheme.textColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      theme.themeDescription,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: currentTheme.mutedTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              AnimatedSwitcher(
                                duration: disableAnimations
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                switchInCurve: Curves.easeOutBack,
                                transitionBuilder: (child, animation) {
                                  if (disableAnimations) return child;
                                  return ScaleTransition(
                                    scale: Tween<double>(begin: 0.5, end: 1.0)
                                        .animate(animation),
                                    child: FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                                  );
                                },
                                child: isSelected
                                    ? Icon(
                                        Icons.check_circle_rounded,
                                        key: const ValueKey('selected'),
                                        color:
                                            currentTheme.activeThemeIconColor,
                                        size: 24,
                                      )
                                    : Icon(
                                        Icons.radio_button_unchecked_rounded,
                                        key: const ValueKey('unselected'),
                                        color: currentTheme.mutedTextColor
                                            .withValues(alpha: 0.5),
                                        size: 22,
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _colorBar(Color color) {
    return Container(
      width: 12,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}
