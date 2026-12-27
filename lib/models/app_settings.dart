import '../themes/themes.dart';

/// User preferences persisted locally in `settings.json`.
class AppSettings {
  const AppSettings({
    this.themeCode = pureBlackThemeCode,
    this.preferSideBySide = true,
    this.enterToSend = true,
    this.hasCompletedOnboarding = false,
  });

  final String themeCode;
  final bool preferSideBySide;
  final bool enterToSend;
  final bool hasCompletedOnboarding;

  AppTheme get appTheme => getThemeByCode(themeCode);

  AppSettings copyWith({
    String? themeCode,
    bool? preferSideBySide,
    bool? enterToSend,
    bool? hasCompletedOnboarding,
  }) {
    return AppSettings(
      themeCode: themeCode ?? this.themeCode,
      preferSideBySide: preferSideBySide ?? this.preferSideBySide,
      enterToSend: enterToSend ?? this.enterToSend,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeCode': themeCode,
        'preferSideBySide': preferSideBySide,
        'enterToSend': enterToSend,
        'hasCompletedOnboarding': hasCompletedOnboarding,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      themeCode: json['themeCode'] as String? ?? pureBlackThemeCode,
      preferSideBySide: json['preferSideBySide'] as bool? ?? true,
      enterToSend: json['enterToSend'] as bool? ?? true,
      hasCompletedOnboarding: json['hasCompletedOnboarding'] as bool? ?? false,
    );
  }
}
