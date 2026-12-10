import 'package:flutter/material.dart';

/// Shared clinical-emergency design system based on the supplied UI package.
class AppTheme {
  const AppTheme._();

  static const Color primaryGreen = Color(0xFF1F7A4D);
  static const Color primaryDark = Color(0xFF145C3A);
  static const Color emergencyRed = Color(0xFFE23D3D);
  static const Color infoBlue = Color(0xFF0284C7);
  static const Color speciesViolet = Color(0xFF7C3AED);
  static const Color warningOrange = Color(0xFFEA580C);
  static const Color hospitalTeal = Color(0xFF0D9488);
  static const Color successGreen = primaryGreen;

  // Backwards-compatible alias for feature widgets that used the old name.
  static const Color primaryBlue = primaryGreen;

  static const Color background = Color(0xFFF9F9FF);
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE2E8F0);
  static const Color inputBorder = Color(0xFFCBD5E1);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textBody = Color(0xFF334155);
  static const Color textMuted = Color(0xFF64748B);

  static ThemeData get light => _theme(Brightness.light);
  static ThemeData get dark => _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final bool isLight = brightness == Brightness.light;
    final Color page = isLight ? background : const Color(0xFF09130E);
    final Color card = isLight ? surface : const Color(0xFF122019);
    final Color ink = isLight ? textDark : const Color(0xFFF1F5F9);
    final Color body = isLight ? textBody : const Color(0xFFCBD5E1);
    final Color muted = isLight ? textMuted : const Color(0xFF94A3B8);
    final Color line = isLight ? border : const Color(0xFF30443A);

    final ColorScheme colors = ColorScheme(
      brightness: brightness,
      primary: primaryGreen,
      onPrimary: Colors.white,
      primaryContainer:
          isLight ? const Color(0xFFDDF5E7) : const Color(0xFF164C32),
      onPrimaryContainer: isLight ? const Color(0xFF073B25) : Colors.white,
      secondary: emergencyRed,
      onSecondary: Colors.white,
      secondaryContainer:
          isLight ? const Color(0xFFFDE8E8) : const Color(0xFF662929),
      onSecondaryContainer: isLight ? const Color(0xFF7F1D1D) : Colors.white,
      tertiary: infoBlue,
      onTertiary: Colors.white,
      tertiaryContainer:
          isLight ? const Color(0xFFE0F2FE) : const Color(0xFF0C4A6E),
      onTertiaryContainer: isLight ? const Color(0xFF075985) : Colors.white,
      error: emergencyRed,
      onError: Colors.white,
      errorContainer:
          isLight ? const Color(0xFFFDE8E8) : const Color(0xFF662929),
      onErrorContainer: isLight ? const Color(0xFF7F1D1D) : Colors.white,
      surface: card,
      onSurface: ink,
      surfaceContainerHighest:
          isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1D2D24),
      onSurfaceVariant: body,
      outline: inputBorder,
      outlineVariant: line,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: ink,
      onInverseSurface: page,
      inversePrimary: const Color(0xFF79D6A4),
    );

    final TextTheme base = ThemeData(
      brightness: brightness,
      useMaterial3: true,
    ).textTheme;
    final TextTheme typography = base.copyWith(
      displaySmall: base.displaySmall?.copyWith(
        fontSize: 36,
        height: 1.12,
        fontWeight: FontWeight.w800,
        color: ink,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        fontSize: 28,
        height: 1.15,
        fontWeight: FontWeight.w800,
        color: ink,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: 24,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: 20,
        height: 1.25,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 20,
        height: 1.25,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 16,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontSize: 14,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.5,
        color: body,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.45,
        color: body,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: 12,
        height: 1.4,
        color: muted,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colors,
      textTheme: typography,
      scaffoldBackgroundColor: page,
      canvasColor: page,
      dividerColor: line,
      iconTheme: IconThemeData(color: isLight ? textBody : muted),
      appBarTheme: AppBarTheme(
        backgroundColor: card,
        foregroundColor: primaryGreen,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 56,
        titleTextStyle: typography.titleLarge?.copyWith(color: ink),
        iconTheme: const IconThemeData(color: primaryGreen),
        shape: Border(bottom: BorderSide(color: line)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shadowColor: Colors.black.withValues(alpha: 0.06),
        surfaceTintColor: Colors.transparent,
        color: card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        hintStyle: TextStyle(color: muted),
        labelStyle: TextStyle(color: body),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryGreen, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: emergencyRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: emergencyRed, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryGreen,
          foregroundColor: Colors.white,
          disabledBackgroundColor: line,
          disabledForegroundColor: muted,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryGreen,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          side: const BorderSide(color: inputBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryGreen,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: CircleBorder(),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: const Color(0xFFDDF5E7),
        disabledColor: line,
        side: BorderSide(color: line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        labelStyle: TextStyle(color: body, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(
          color: primaryDark,
          fontWeight: FontWeight.w700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: card,
        indicatorColor: const Color(0xFFDDF5E7),
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? primaryGreen : muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected) ? primaryGreen : muted,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: card,
        selectedItemColor: primaryGreen,
        unselectedItemColor: muted,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: textDark,
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: primaryGreen,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
    );
  }
}
