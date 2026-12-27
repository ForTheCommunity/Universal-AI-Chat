import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

const String amoledThemeCode = 'amoled';

class AmoledTheme extends AppTheme {
  const AmoledTheme();

  @override
  String get themeName => 'AMOLED';
  @override
  String get themeCode => amoledThemeCode;
  @override
  String get themeDescription => 'Pitch black for OLED displays with amber accents';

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
  Color get cardColor => const Color(0xFF141414);
  @override
  Color get surfaceVariantColor => const Color(0xFF1C1C1E);
  @override
  Color get borderColor => const Color(0xFF2C2C2E);

  @override
  Color get primaryColor => const Color(0xFFFF9F0A);
  @override
  Color get onPrimaryColor => Colors.black;
  @override
  Color get primaryContainerColor => const Color(0xFF332100);
  @override
  Color get onPrimaryContainerColor => const Color(0xFFFFD699);

  @override
  Color get secondaryColor => const Color(0xFF0A84FF);
  @override
  Color get secondaryContainerColor => const Color(0xFF1C1C1E);
  @override
  Color get onSecondaryContainerColor => Colors.white;

  @override
  Color get textColor => Colors.white;
  @override
  Color get mutedTextColor => const Color(0xFF8E8E93);

  @override
  Color get errorColor => const Color(0xFFFF453A);
  @override
  Color get onErrorColor => Colors.white;
  @override
  Color get errorContainerColor => const Color(0xFF3A1010);
  @override
  Color get onErrorContainerColor => const Color(0xFFFFB4AB);

  @override
  Color get successColor => const Color(0xFF30D158);
  @override
  Color get activeThemeIconColor => const Color(0xFFFF9F0A);
}
