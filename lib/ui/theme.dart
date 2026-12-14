import 'package:flutter/material.dart';

/// Kore's look: a near-black or off-white ground, warm text and one amber
/// accent. Roboto for UI and body text, Lora for display, headlines and large
/// titles; both are bundled in assets/fonts, so no font is fetched at runtime.
ThemeData koreTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme.fromSeed(seedColor: _amber, brightness: brightness)
      .copyWith(
        // Amber reads as text on the dark ground; on the light one it needs a
        // darker shade, so filled buttons keep the bright amber as a container.
        primary: dark ? _amber : const Color(0xFF8A5A00),
        onPrimary: dark ? _onAmber : Colors.white,
        primaryContainer: _amber,
        onPrimaryContainer: _onAmber,
        secondaryContainer: dark
            ? const Color(0xFF2A2418)
            : const Color(0xFFF7E9C8),
        onSecondaryContainer: dark ? _amber : const Color(0xFF7A4F00),
        surface: dark ? const Color(0xFF101114) : const Color(0xFFFAFAF7),
        onSurface: dark ? const Color(0xFFF1EDE6) : const Color(0xFF16171A),
        onSurfaceVariant: dark
            ? const Color(0xFF9EA0A8)
            : const Color(0xFF5E6168),
        surfaceContainerLow: dark
            ? const Color(0xFF16171B)
            : const Color(0xFFF4F3EF),
        surfaceContainer: dark
            ? const Color(0xFF1A1C21)
            : const Color(0xFFEFEEE9),
        surfaceContainerHigh: dark
            ? const Color(0xFF23262D)
            : const Color(0xFFE6E4DE),
        surfaceContainerHighest: dark
            ? const Color(0xFF2B2F37)
            : const Color(0xFFDDDBD4),
        outline: dark ? const Color(0xFF33363E) : const Color(0xFFD3D2CC),
        outlineVariant: dark
            ? const Color(0xFF2A2D34)
            : const Color(0xFFE2E2DD),
      );
  final base = ThemeData(
    colorScheme: colors,
    useMaterial3: true,
    fontFamily: 'Roboto',
    scaffoldBackgroundColor: colors.surface,
  );
  TextStyle? lora(TextStyle? style) => style?.copyWith(fontFamily: 'Lora');
  final text = base.textTheme;
  return base.copyWith(
    textTheme: text.copyWith(
      displayLarge: lora(text.displayLarge),
      displayMedium: lora(text.displayMedium),
      displaySmall: lora(text.displaySmall),
      headlineLarge: lora(text.headlineLarge),
      headlineMedium: lora(text.headlineMedium),
      headlineSmall: lora(text.headlineSmall),
      titleLarge: lora(text.titleLarge),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        textStyle: text.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
  );
}

const _amber = Color(0xFFF0B44C);
const _onAmber = Color(0xFF1A1408);
