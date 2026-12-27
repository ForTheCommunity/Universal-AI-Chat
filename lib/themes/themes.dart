import 'amoled_theme.dart';
import 'app_theme.dart';
import 'dark_theme.dart';
import 'light_theme.dart';
import 'matrix_theme.dart';
import 'pure_black_theme.dart';

export 'amoled_theme.dart';
export 'app_theme.dart';
export 'dark_theme.dart';
export 'light_theme.dart';
export 'matrix_theme.dart';
export 'pure_black_theme.dart';

/// All available themes in Universal AI Chat.
const List<AppTheme> availableThemes = [
  PureBlackTheme(),
  DarkTheme(),
  AmoledTheme(),
  MatrixTheme(),
  LightTheme(),
];

/// Returns an [AppTheme] matching [themeCode], defaulting to [PureBlackTheme].
AppTheme getThemeByCode(String? themeCode) {
  if (themeCode == null) return const PureBlackTheme();
  return availableThemes.firstWhere(
    (theme) => theme.themeCode == themeCode,
    orElse: () => const PureBlackTheme(),
  );
}
