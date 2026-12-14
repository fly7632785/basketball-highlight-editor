// lib/theme/app_theme.dart
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'tokens.dart';

ThemeData appTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final colors = isDark ? darkAppColors : lightAppColors;
  final neutralBase = isDark ? Colors.white : Colors.black;
  final neutralHover = neutralBase.withValues(alpha: isDark ? 0.06 : 0.045);
  final neutralFocus = neutralBase.withValues(alpha: isDark ? 0.09 : 0.07);
  final neutralPress = neutralBase.withValues(alpha: isDark ? 0.10 : 0.08);
  final neutralOverlay = WidgetStateProperty.resolveWith<Color?>((states) {
    if (states.contains(WidgetState.pressed)) return neutralPress;
    if (states.contains(WidgetState.focused)) return neutralFocus;
    if (states.contains(WidgetState.hovered)) return neutralHover;
    return Colors.transparent;
  });
  final scheme = ColorScheme.fromSeed(
    seedColor: colors.orange,
    brightness: brightness,
    surface: colors.surface,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme.copyWith(
      primary: colors.orange,
      onPrimary: Colors.white,
      secondary: colors.orange,
      onSecondary: Colors.white,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: colors.background,
      surfaceContainerLow: colors.surface,
      surfaceContainer: colors.surface2,
      surfaceContainerHigh: colors.surface3,
      surfaceContainerHighest: colors.surface3,
    ),
    scaffoldBackgroundColor: colors.background,
    hoverColor: neutralHover,
    highlightColor: neutralPress,
    focusColor: neutralFocus,
    splashFactory: NoSplash.splashFactory,
    fontFamily: 'Inter',
    extensions: [colors],
  );
  return base.copyWith(
    textTheme: _buildTextTheme(colors),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .64),
      shadowColor: Colors.black.withValues(alpha: .28),
      elevation: 18,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.md),
        side: BorderSide(color: colors.borderStrong),
      ),
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: colors.textPrimary,
      ),
      contentTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 13,
        height: 1.5,
        color: colors.textSecondary,
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      iconColor: colors.orange,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colors.textSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CsRadius.sm),
        ),
        splashFactory: NoSplash.splashFactory,
      ).copyWith(overlayColor: neutralOverlay),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CsRadius.sm),
        ),
        splashFactory: NoSplash.splashFactory,
      ).copyWith(overlayColor: neutralOverlay),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.orangeFill,
        foregroundColor: colors.onOrange,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CsRadius.sm),
        ),
        splashFactory: NoSplash.splashFactory,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.textPrimary,
        side: BorderSide(color: colors.borderStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CsRadius.sm),
        ),
        splashFactory: NoSplash.splashFactory,
      ).copyWith(overlayColor: neutralOverlay),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.surface2),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(6),
        shadowColor: WidgetStatePropertyAll(
          Colors.black.withValues(alpha: isDark ? 0.36 : 0.14),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CsRadius.md),
            side: BorderSide(color: colors.borderStrong),
          ),
        ),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        overlayColor: neutralOverlay,
        splashFactory: NoSplash.splashFactory,
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CsRadius.sm),
          ),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surface2,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0.36 : 0.14),
      menuPadding: const EdgeInsets.all(6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.md),
        side: BorderSide(color: colors.borderStrong),
      ),
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.lg),
        side: BorderSide(color: colors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface3,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CsRadius.md),
        borderSide: BorderSide(color: colors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CsRadius.md),
        borderSide: BorderSide(color: colors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CsRadius.md),
        borderSide: BorderSide(color: colors.orange, width: 2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CsRadius.md),
        borderSide: BorderSide(color: colors.error, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.orange,
      selectionColor: colors.orange.withValues(alpha: 0.25),
      selectionHandleColor: colors.orange,
    ),
    dividerTheme: DividerThemeData(color: colors.border, thickness: 1),
    chipTheme: ChipThemeData(
      backgroundColor: colors.surface3,
      surfaceTintColor: Colors.transparent,
      labelStyle: TextStyle(
        color: colors.textPrimary,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.full),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.orange.withValues(alpha: 0.15),
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          color: colors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );
}

TextTheme _buildTextTheme(AppColors colors) => TextTheme(
  displayLarge: TextStyle(
    fontFamily: 'Inter',
    fontSize: 28,
    fontWeight: FontWeight.w500,
    height: 1.15,
    letterSpacing: -0.6,
    color: colors.textPrimary,
  ),
  displayMedium: TextStyle(
    fontFamily: 'Inter',
    fontSize: 22,
    fontWeight: FontWeight.w500,
    height: 1.2,
    letterSpacing: -0.35,
    color: colors.textPrimary,
  ),
  displaySmall: TextStyle(fontFamily: 'Inter', color: colors.textPrimary),
  headlineLarge: TextStyle(fontFamily: 'Inter', color: colors.textPrimary),
  headlineMedium: TextStyle(fontFamily: 'Inter', color: colors.textPrimary),
  headlineSmall: TextStyle(fontFamily: 'Inter', color: colors.textPrimary),
  titleLarge: TextStyle(
    fontFamily: 'Inter',
    fontSize: 18,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.15,
    color: colors.textPrimary,
  ),
  titleMedium: TextStyle(
    fontFamily: 'Inter',
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: colors.textPrimary,
  ),
  titleSmall: TextStyle(fontFamily: 'Inter', color: colors.textPrimary),
  bodyLarge: TextStyle(
    fontFamily: 'Inter',
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: colors.textPrimary,
  ),
  bodyMedium: TextStyle(
    fontFamily: 'Inter',
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: colors.textPrimary,
  ),
  bodySmall: TextStyle(fontFamily: 'Inter', color: colors.textPrimary),
  labelLarge: TextStyle(
    fontFamily: 'Inter',
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: colors.textPrimary,
  ),
  labelMedium: TextStyle(
    fontFamily: 'Inter',
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: colors.textPrimary,
  ),
  labelSmall: TextStyle(
    fontFamily: 'Inter',
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: colors.textPrimary,
  ),
);

TextStyle numericTextStyle(TextStyle base) =>
    base.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
