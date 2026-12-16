import 'dart:ui' show FontVariation;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTypography {
  static const String displayFamily = 'Manrope';
  static const String dataFamily = 'Inter';
  static const List<String> fallbackFamilies = [
    'Inter',
    'Roboto',
    'Arial',
    'sans-serif',
  ];

  static TextTheme textTheme(Brightness brightness) {
    final Color foreground = brightness == Brightness.dark
        ? AppColors.darkMainText
        : AppColors.mainText;
    final Color secondary = brightness == Brightness.dark
        ? AppColors.darkSecondaryText
        : AppColors.secondaryText;

    TextStyle style({
      required double size,
      required FontWeight weight,
      double height = 1.4,
      String family = displayFamily,
    }) {
      return TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallbackFamilies,
        fontVariations: [FontVariation('wght', weight.value.toDouble())],
        fontSize: size,
        fontWeight: weight,
        height: height,
        color: foreground,
      );
    }

    return TextTheme(
      displayLarge: style(size: 56, weight: FontWeight.w700, height: 1.08),
      displayMedium: style(size: 44, weight: FontWeight.w700, height: 1.12),
      displaySmall: style(size: 36, weight: FontWeight.w700, height: 1.18),
      headlineLarge: style(size: 32, weight: FontWeight.w700, height: 1.2),
      headlineMedium: style(size: 28, weight: FontWeight.w700, height: 1.25),
      headlineSmall: style(size: 24, weight: FontWeight.w700, height: 1.3),
      titleLarge: style(size: 20, weight: FontWeight.w700, height: 1.3),
      titleMedium: style(size: 16, weight: FontWeight.w600, height: 1.4),
      titleSmall: style(size: 14, weight: FontWeight.w600, height: 1.4),
      bodyLarge: style(
        size: 16,
        weight: FontWeight.w400,
      ).copyWith(color: secondary),
      bodyMedium: style(
        size: 14,
        weight: FontWeight.w400,
      ).copyWith(color: secondary),
      bodySmall: style(
        size: 12,
        weight: FontWeight.w400,
      ).copyWith(color: secondary),
      labelLarge: style(size: 14, weight: FontWeight.w600),
      labelMedium: style(size: 12, weight: FontWeight.w600),
      labelSmall: style(size: 11, weight: FontWeight.w600),
    );
  }

  static TextTheme dataTextTheme(Brightness brightness) {
    final TextTheme base = textTheme(brightness);

    TextStyle? dataStyle(TextStyle? style) => style?.copyWith(
      fontFamily: dataFamily,
      fontFamilyFallback: fallbackFamilies,
      fontVariations: [
        FontVariation('opsz', style.fontSize ?? 14),
        FontVariation('wght', style.fontWeight?.value.toDouble() ?? 400),
      ],
    );

    return base.copyWith(
      bodyLarge: dataStyle(base.bodyLarge),
      bodyMedium: dataStyle(base.bodyMedium),
      bodySmall: dataStyle(base.bodySmall),
      labelLarge: dataStyle(base.labelLarge),
      labelMedium: dataStyle(base.labelMedium),
      labelSmall: dataStyle(base.labelSmall),
    );
  }
}
