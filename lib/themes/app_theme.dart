import 'package:material_ui/material_ui.dart';

abstract class AppTheme {
  const AppTheme();

  String get themeName;
  String get themeCode;
  String get themeDescription;

  Brightness get brightness;
  Brightness get statusBarIconBrightness;

  Color get scaffoldColor;
  Color get sidebarColor;
  Color get appBarBackgroundColor;
  Color get appBarTextColor;

  Color get cardColor;
  Color get surfaceVariantColor;
  Color get borderColor;

  Color get primaryColor;
  Color get onPrimaryColor;
  Color get primaryContainerColor;
  Color get onPrimaryContainerColor;

  Color get secondaryColor;
  Color get secondaryContainerColor;
  Color get onSecondaryContainerColor;

  Color get textColor;
  Color get mutedTextColor;

  Color get errorColor;
  Color get onErrorColor;
  Color get errorContainerColor;
  Color get onErrorContainerColor;

  Color get successColor;
  Color get activeThemeIconColor;

  /// Converts this [AppTheme] into a complete Material 3 [ThemeData].
  ThemeData toThemeData() {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: primaryColor,
      onPrimary: onPrimaryColor,
      primaryContainer: primaryContainerColor,
      onPrimaryContainer: onPrimaryContainerColor,
      secondary: secondaryColor,
      onSecondary: onPrimaryColor,
      secondaryContainer: secondaryContainerColor,
      onSecondaryContainer: onSecondaryContainerColor,
      tertiary: successColor,
      onTertiary: onPrimaryColor,
      tertiaryContainer: surfaceVariantColor,
      onTertiaryContainer: textColor,
      error: errorColor,
      onError: onErrorColor,
      errorContainer: errorContainerColor,
      onErrorContainer: onErrorContainerColor,
      surface: scaffoldColor,
      onSurface: textColor,
      surfaceContainerLowest: sidebarColor,
      surfaceContainerLow: cardColor,
      surfaceContainer: cardColor,
      surfaceContainerHigh: surfaceVariantColor,
      surfaceContainerHighest: surfaceVariantColor,
      onSurfaceVariant: mutedTextColor,
      outline: borderColor,
      outlineVariant: borderColor,
      shadow: Colors.black,
      scrim: Colors.black54,
      inverseSurface: textColor,
      onInverseSurface: scaffoldColor,
      inversePrimary: primaryContainerColor,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldColor,
      appBarTheme: AppBarTheme(
        backgroundColor: appBarBackgroundColor,
        foregroundColor: appBarTextColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: sidebarColor,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderColor),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor),
        ),
      ),
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceVariantColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primaryColor, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceVariantColor,
        selectedColor: primaryContainerColor,
        side: BorderSide(color: borderColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: cardColor,
        contentTextStyle: TextStyle(color: textColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: primaryColor.withValues(alpha: 0.6)),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
