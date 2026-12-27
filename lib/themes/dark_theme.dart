import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

const String darkThemeCode = 'dark';

class DarkTheme extends AppTheme {
  const DarkTheme();

  @override
  String get themeName => 'Dark';
  @override
  String get themeCode => darkThemeCode;
  @override
  String get themeDescription => 'Modern slate dark theme with blue accents';

  @override
  Brightness get brightness => Brightness.dark;
  @override
  Brightness get statusBarIconBrightness => Brightness.light;

  @override
  Color get scaffoldColor => const Color(0xFF0F1115);
  @override
  Color get sidebarColor => const Color(0xFF14171E);
  @override
  Color get appBarBackgroundColor => const Color(0xFF161920);
  @override
  Color get appBarTextColor => Colors.white;

  @override
  Color get cardColor => const Color(0xFF1A1D24);
  @override
  Color get surfaceVariantColor => const Color(0xFF1E222B);
  @override
  Color get borderColor => const Color(0xFF2D3545);

  @override
  Color get primaryColor => const Color(0xFF3B82F6);
  @override
  Color get onPrimaryColor => Colors.white;
  @override
  Color get primaryContainerColor => const Color(0xFF1D3557);
  @override
  Color get onPrimaryContainerColor => const Color(0xFFDBEAFE);

  @override
  Color get secondaryColor => const Color(0xFF60A5FA);
  @override
  Color get secondaryContainerColor => const Color(0xFF1E293B);
  @override
  Color get onSecondaryContainerColor => const Color(0xFFE2E8F0);

  @override
  Color get textColor => const Color(0xFFF3F4F6);
  @override
  Color get mutedTextColor => const Color(0xFF94A3B8);

  @override
  Color get errorColor => const Color(0xFFEF4444);
  @override
  Color get onErrorColor => Colors.white;
  @override
  Color get errorContainerColor => const Color(0xFF451A1A);
  @override
  Color get onErrorContainerColor => const Color(0xFFFECACA);

  @override
  Color get successColor => const Color(0xFF4ADE80);
  @override
  Color get activeThemeIconColor => const Color(0xFF3B82F6);
}
