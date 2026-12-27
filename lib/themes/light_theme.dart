import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

const String lightThemeCode = 'light';

class LightTheme extends AppTheme {
  const LightTheme();

  @override
  String get themeName => 'Light';
  @override
  String get themeCode => lightThemeCode;
  @override
  String get themeDescription => 'Clean bright theme for daytime reading';

  @override
  Brightness get brightness => Brightness.light;
  @override
  Brightness get statusBarIconBrightness => Brightness.dark;

  @override
  Color get scaffoldColor => const Color(0xFFF8FAFC);
  @override
  Color get sidebarColor => const Color(0xFFF1F5F9);
  @override
  Color get appBarBackgroundColor => Colors.white;
  @override
  Color get appBarTextColor => const Color(0xFF0F172A);

  @override
  Color get cardColor => Colors.white;
  @override
  Color get surfaceVariantColor => const Color(0xFFEFF3F8);
  @override
  Color get borderColor => const Color(0xFFCBD5E1);

  @override
  Color get primaryColor => const Color(0xFF4F46E5);
  @override
  Color get onPrimaryColor => Colors.white;
  @override
  Color get primaryContainerColor => const Color(0xFFE0E7FF);
  @override
  Color get onPrimaryContainerColor => const Color(0xFF1E1B4B);

  @override
  Color get secondaryColor => const Color(0xFF0284C7);
  @override
  Color get secondaryContainerColor => const Color(0xFFE0F2FE);
  @override
  Color get onSecondaryContainerColor => const Color(0xFF0C4A6E);

  @override
  Color get textColor => const Color(0xFF0F172A);
  @override
  Color get mutedTextColor => const Color(0xFF64748B);

  @override
  Color get errorColor => const Color(0xFFDC2626);
  @override
  Color get onErrorColor => Colors.white;
  @override
  Color get errorContainerColor => const Color(0xFFFEE2E2);
  @override
  Color get onErrorContainerColor => const Color(0xFF7F1D1D);

  @override
  Color get successColor => const Color(0xFF16A34A);
  @override
  Color get activeThemeIconColor => const Color(0xFF4F46E5);
}
