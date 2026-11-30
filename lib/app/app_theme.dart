import 'package:flutter/material.dart';

/// Brand palette for the medicine reminder app.
abstract final class AppColors {
  static const primary = Color(0xFF167D65); // Calm Teal
  static const secondary = Color(0xFFBDEAD6); // Mint
  static const accent = Color(0xFFF6C969); // Soft Amber
  static const background = Color(0xFFE8F5EE); // Soft Mint White

  static const onPrimary = Color(0xFFFFFFFF);
  static const onSecondary = Color(0xFF0F3D31);
  static const onAccent = Color(0xFF3D2E10);
  static const onBackground = Color(0xFF1A2E28);
  static const onSurfaceVariant = Color(0xFF3F4F4A);
}

/// Material 3 theme using [AppColors].
ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: Color(0xFFA8D9C8),
    onPrimaryContainer: AppColors.onBackground,
    secondary: AppColors.secondary,
    onSecondary: AppColors.onSecondary,
    secondaryContainer: Color(0xFFD4F2E6),
    onSecondaryContainer: AppColors.onBackground,
    tertiary: AppColors.accent,
    onTertiary: AppColors.onAccent,
    tertiaryContainer: Color(0xFFFFE8B8),
    onTertiaryContainer: AppColors.onAccent,
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF410002),
    surface: AppColors.background,
    onSurface: AppColors.onBackground,
    onSurfaceVariant: AppColors.onSurfaceVariant,
    outline: Color(0xFF6F7F79),
    outlineVariant: Color(0xFFBFC9C4),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF2E3835),
    onInverseSurface: Color(0xFFEFF5F2),
    inversePrimary: Color(0xFF7BCBB0),
    surfaceTint: AppColors.primary,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.onPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.accent,
      foregroundColor: AppColors.onAccent,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.secondary.withValues(alpha: 0.6),
      selectedColor: AppColors.secondary,
      labelStyle: const TextStyle(color: AppColors.onBackground),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.background,
      indicatorColor: AppColors.secondary,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          color: selected ? AppColors.primary : AppColors.onSurfaceVariant,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        );
      }),
    ),
  );
}