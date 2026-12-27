import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

const String matrixThemeCode = 'matrix';

class MatrixTheme extends AppTheme {
  const MatrixTheme();

  @override
  String get themeName => 'Matrix';
  @override
  String get themeCode => matrixThemeCode;
  @override
  String get themeDescription => 'Classic terminal hacker green on black';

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
  Color get appBarTextColor => const Color(0xFF00FF00);

  @override
  Color get cardColor => const Color(0xFF0C120C);
  @override
  Color get surfaceVariantColor => const Color(0xFF102016);
  @override
  Color get borderColor => const Color(0xFF0E6E14);

  @override
  Color get primaryColor => const Color(0xFF00FF08);
  @override
  Color get onPrimaryColor => Colors.black;
  @override
  Color get primaryContainerColor => const Color(0xFF09360B);
  @override
  Color get onPrimaryContainerColor => const Color(0xFF8CFF90);

  @override
  Color get secondaryColor => const Color(0xFF00FFF7);
  @override
  Color get secondaryContainerColor => const Color(0xFF0B241E);
  @override
  Color get onSecondaryContainerColor => const Color(0xFFA7FFEB);

  @override
  Color get textColor => const Color(0xFFE8FFE8);
  @override
  Color get mutedTextColor => const Color(0xFF4DFF6A);

  @override
  Color get errorColor => const Color(0xFFFF2A2A);
  @override
  Color get onErrorColor => Colors.white;
  @override
  Color get errorContainerColor => const Color(0xFF330606);
  @override
  Color get onErrorContainerColor => const Color(0xFFFF9E9E);

  @override
  Color get successColor => const Color(0xFF00FF08);
  @override
  Color get activeThemeIconColor => const Color(0xFF00FF08);
}
