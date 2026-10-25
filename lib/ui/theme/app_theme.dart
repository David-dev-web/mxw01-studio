import 'package:flutter/material.dart';

@immutable
class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  const AppThemeTokens({required this.glassOpacity});

  final double glassOpacity;

  @override
  AppThemeTokens copyWith({double? glassOpacity}) =>
      AppThemeTokens(glassOpacity: glassOpacity ?? this.glassOpacity);

  @override
  AppThemeTokens lerp(covariant AppThemeTokens? other, double t) =>
      AppThemeTokens(
        glassOpacity: other == null
            ? glassOpacity
            : glassOpacity + (other.glassOpacity - glassOpacity) * t,
      );
}

/// Material 3 theme tokens for MXW01 Studio.
class AppTheme {
  AppTheme._();

  static const Color _seedColor = Color(0xFF00A9BC);

  static ThemeData light({
    ColorScheme? dynamicScheme,
    double glassOpacity = 0.68,
  }) => _build(Brightness.light, dynamicScheme, glassOpacity);

  static ThemeData dark({
    ColorScheme? dynamicScheme,
    double glassOpacity = 0.68,
  }) => _build(Brightness.dark, dynamicScheme, glassOpacity);

  static ThemeData _build(
    Brightness brightness,
    ColorScheme? dynamicScheme,
    double glassOpacity,
  ) {
    final scheme =
        dynamicScheme ??
        ColorScheme.fromSeed(seedColor: _seedColor, brightness: brightness);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [AppThemeTokens(glassOpacity: glassOpacity)],
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? const Color(0xFF0B1117)
          : const Color(0xFFF3F6F8),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.56),
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.42),
        thickness: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        behavior: SnackBarBehavior.floating,
      ),
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }

  static BoxDecoration glassCard(
    BuildContext context, {
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(24)),
    double? opacity,
    bool showHighlight = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveOpacity =
        (opacity ??
                Theme.of(context).extension<AppThemeTokens>()?.glassOpacity ??
                0.68)
            .clamp(0.25, 1)
            .toDouble();
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(
            alpha:
                (isDark ? 0.09 : (showHighlight ? 0.48 : 0.36)) *
                effectiveOpacity,
          ),
          scheme.surface.withValues(
            alpha: (isDark ? 0.72 : 1) * effectiveOpacity,
          ),
        ],
      ),
      borderRadius: borderRadius,
      border: Border.all(
        color: scheme.onSurface.withValues(alpha: isDark ? 0.16 : 0.12),
      ),
      boxShadow: [
        BoxShadow(
          color: scheme.shadow.withValues(alpha: 0.035),
          blurRadius: 18,
          offset: const Offset(0, 5),
        ),
      ],
    );
  }

  static BoxDecoration headerGradient(ColorScheme scheme) => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        scheme.primaryContainer.withValues(alpha: 0.24),
        scheme.tertiaryContainer.withValues(alpha: 0.12),
        Colors.transparent,
      ],
    ),
  );
}
