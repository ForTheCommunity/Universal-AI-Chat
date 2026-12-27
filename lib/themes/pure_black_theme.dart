import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

const String pureBlackThemeCode = 'pure_black';

/// True pitch-black (#000000) monochrome OLED theme with crisp high-contrast white accents.
class PureBlackTheme extends AppTheme {
  const PureBlackTheme();

  @override
  String get themeName => 'Pure Black';
  @override
  String get themeCode => pureBlackThemeCode;
  @override
  String get themeDescription => 'True #000000 pitch black monochrome OLED theme';

  @override
  Brightness get brightness => Brightness.dark;
  @override
  Brightness get statusBarIconBrightness => Brightness.light;

  @override
  Color get scaffoldColor => Colors.black;
  @override
  Color get sidebarColor => Colors.black;
  @override
  Color get appBarBackgroundColor => Colors.black;
  @override
  Color get appBarTextColor => Colors.white;

  @override
  Color get cardColor => const Color(0xFF0A0A0A);
  @override
  Color get surfaceVariantColor => const Color(0xFF121212);
  @override
  Color get borderColor => const Color(0xFF242424);

  @override
  Color get primaryColor => Colors.white;
  @override
  Color get onPrimaryColor => Colors.black;
  @override
  Color get primaryContainerColor => const Color(0xFF1C1C1C);
  @override
  Color get onPrimaryContainerColor => Colors.white;

  @override
  Color get secondaryColor => const Color(0xFFD4D4D8);
  @override
  Color get secondaryContainerColor => const Color(0xFF161616);
  @override
  Color get onSecondaryContainerColor => const Color(0xFFE4E4E7);

  @override
  Color get textColor => Colors.white;
  @override
  Color get mutedTextColor => const Color(0xFF8E8E93);

  @override
  Color get errorColor => const Color(0xFFFF453A);
  @override
  Color get onErrorColor => Colors.black;
  @override
  Color get errorContainerColor => const Color(0xFF2B0B0A);
  @override
  Color get onErrorContainerColor => const Color(0xFFFFB4AB);

  @override
  Color get successColor => const Color(0xFF30D158);
  @override
  Color get activeThemeIconColor => Colors.white;
}
