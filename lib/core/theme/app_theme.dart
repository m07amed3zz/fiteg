import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

class AppTheme {
  static const String fontFamily = 'NotoSansArabic';
  static const List<String> fontFamilyFallback = ['Roboto'];

  static ThemeData dark() => _build(Brightness.dark);
  static ThemeData light() => _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: isDark ? Brand.amber : const Color(0xFFA8500F),
      onPrimary: isDark ? const Color(0xFF251400) : Colors.white,
      primaryContainer: isDark ? const Color(0xFF3B2810) : const Color(0xFFFFE6CB),
      onPrimaryContainer: isDark ? const Color(0xFFFFD9A8) : const Color(0xFF42280A),
      secondary: Brand.amberDeep,
      onSecondary: Colors.white,
      secondaryContainer: isDark ? const Color(0xFF3A2114) : const Color(0xFFFFE1D3),
      onSecondaryContainer: isDark ? const Color(0xFFFFC8AC) : const Color(0xFF3E1D0C),
      tertiary: Brand.sage,
      onTertiary: const Color(0xFF08251A),
      error: const Color(0xFFFF6B5E),
      onError: Colors.white,
      surface: isDark ? Brand.charcoal : const Color(0xFFFAF6F1),
      onSurface: isDark ? Brand.cream : const Color(0xFF1B1712),
      surfaceContainerLowest: isDark ? const Color(0xFF0E0F11) : Colors.white,
      surfaceContainerLow: isDark ? const Color(0xFF141519) : const Color(0xFFF7F2EB),
      surfaceContainer: isDark ? Brand.card : Colors.white,
      surfaceContainerHigh: isDark ? Brand.cardRaised : const Color(0xFFF1E9DF),
      surfaceContainerHighest: isDark ? const Color(0xFF26282E) : const Color(0xFFE8DED1),
      onSurfaceVariant: isDark ? Brand.muted : const Color(0xFF5A5248),
      outline: isDark ? Brand.line : const Color(0xFFD8CCBD),
      outlineVariant: isDark ? const Color(0xFF23252A) : const Color(0xFFEADFD2),
      inverseSurface: isDark ? Brand.cream : Brand.charcoal,
      onInverseSurface: isDark ? Brand.charcoal : Brand.cream,
      inversePrimary: Brand.amberDeep,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      scaffoldBackgroundColor: isDark ? scheme.surface : const Color(0xFFF1E9DF),
    );

    final text = base.textTheme.copyWith(
      displayLarge: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 44, height: 1.22, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: scheme.onSurface),
      displaySmall: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 34, height: 1.3, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: scheme.onSurface),
      headlineMedium: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 30, height: 1.28, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: scheme.onSurface),
      headlineSmall: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 24, height: 1.25, fontWeight: FontWeight.w700, color: scheme.onSurface),
      titleLarge: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 19, height: 1.35, fontWeight: FontWeight.w600, color: scheme.onSurface),
      titleMedium: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 16, height: 1.4, fontWeight: FontWeight.w600, color: scheme.onSurface),
      titleSmall: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w600, color: scheme.onSurface),
      bodyLarge: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 15, height: 1.7, color: scheme.onSurface),
      bodyMedium: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 13.5, height: 1.6, color: scheme.onSurfaceVariant),
      bodySmall: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 12.5, height: 1.5, color: scheme.onSurfaceVariant),
      labelLarge: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 14, height: 1.2, fontWeight: FontWeight.w600, color: scheme.onSurface),
      labelMedium: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: 0.8, color: scheme.onSurfaceVariant),
      labelSmall: TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 10.5, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: scheme.onSurfaceVariant),
    );

    return base.copyWith(
      textTheme: text,
      // An off switch was nearly invisible on the dark card: give the track and
      // its outline their own tones in both themes.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? Colors.white : scheme.onSurfaceVariant),
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected)
            ? scheme.primary
            : (isDark ? const Color(0xFF3A3D45) : const Color(0xFFD8CCBD))),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : (isDark ? const Color(0xFF5A5F6B) : const Color(0xFFB9AC9B))),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.card)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 74,
        backgroundColor: isDark ? const Color(0xFF121316) : Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 24,
              color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
            )),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF131418) : Colors.white,
        hintStyle: text.bodyMedium,
        contentPadding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.field), borderSide: BorderSide(color: scheme.outlineVariant)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.field), borderSide: BorderSide(color: scheme.outlineVariant)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.field), borderSide: BorderSide(color: scheme.primary, width: 1.4)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: Insets.xl),
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          textStyle: text.labelLarge?.copyWith(color: scheme.onPrimary, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.pill)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 50),
          side: BorderSide(color: scheme.outlineVariant),
          foregroundColor: scheme.onSurface,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.pill)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? const Color(0xFF15161A) : Colors.white,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: text.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.pill)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      }),
    );
  }
}
