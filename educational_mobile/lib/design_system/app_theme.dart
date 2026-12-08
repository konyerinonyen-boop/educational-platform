import 'package:material_ui/material_ui.dart';

import 'tokens/app_colors.dart';
import 'tokens/app_elevation.dart';
import 'tokens/app_radii.dart';
import 'tokens/app_spacing.dart';
import 'tokens/app_typography.dart';

abstract final class AppTheme {
  static ThemeData get light => _buildTheme(Brightness.light);
  static ThemeData get dark => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final ColorScheme colorScheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: isDark ? const Color(0xFF173A70) : AppColors.lightBlue,
      onPrimaryContainer: isDark
          ? AppColors.darkMainText
          : AppColors.primaryDark,
      secondary: isDark ? const Color(0xFF8CB4FF) : AppColors.primaryDark,
      onSecondary: isDark ? AppColors.darkBackground : Colors.white,
      secondaryContainer: isDark
          ? const Color(0xFF1A2A42)
          : AppColors.lightBlue,
      onSecondaryContainer: isDark
          ? AppColors.darkMainText
          : AppColors.primaryDark,
      surface: isDark ? AppColors.darkSurface : AppColors.surface,
      onSurface: isDark ? AppColors.darkMainText : AppColors.mainText,
      error: isDark ? const Color(0xFFFF8A80) : AppColors.error,
      onError: Colors.white,
      outline: isDark ? AppColors.darkBorder : AppColors.border,
      outlineVariant: isDark
          ? const Color(0xFF34445C)
          : const Color(0xFFCBD5E1),
      shadow: Colors.black,
      scrim: Colors.black54,
      inverseSurface: isDark ? AppColors.background : AppColors.darkSurface,
      onInverseSurface: isDark ? AppColors.mainText : AppColors.darkMainText,
      inversePrimary: const Color(0xFF9BBEFF),
      surfaceTint: AppColors.primary,
    );
    final Color pageBackground = isDark
        ? AppColors.darkBackground
        : AppColors.background;
    final BorderRadius inputRadius = BorderRadius.circular(AppRadii.md);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: pageBackground,
      textTheme: AppTypography.textTheme(brightness),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: colorScheme.outline),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: pageBackground,
        foregroundColor: colorScheme.onSurface,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: AppTypography.textTheme(brightness).titleLarge,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
        labelStyle: AppTypography.textTheme(brightness).bodyMedium,
        hintStyle: AppTypography.textTheme(brightness).bodyMedium?.copyWith(
          color: isDark ? AppColors.darkSecondaryText : AppColors.secondaryText,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          elevation: 0,
          textStyle: AppTypography.textTheme(brightness).labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          textStyle: AppTypography.textTheme(brightness).labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          side: BorderSide(color: colorScheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          textStyle: AppTypography.textTheme(brightness).labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm),
          ),
          textStyle: AppTypography.textTheme(brightness).labelLarge,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.xl),
        ),
        titleTextStyle: AppTypography.textTheme(brightness).titleLarge,
        contentTextStyle: AppTypography.textTheme(brightness).bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.xl),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.secondaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          AppTypography.textTheme(brightness).labelMedium,
        ),
        elevation: 0,
        height: 72,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.secondaryContainer,
        selectedLabelTextStyle: AppTypography.textTheme(brightness).labelMedium,
        unselectedLabelTextStyle: AppTypography.textTheme(brightness)
            .labelMedium
            ?.copyWith(color: colorScheme.onSurfaceVariant),
        groupAlignment: -0.8,
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outline,
        thickness: 1,
        space: AppSpacing.lg,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: AppTypography.textTheme(brightness).bodyMedium
            ?.copyWith(color: colorScheme.onInverseSurface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),
      extensions: [
        AppSurfaceStyles(
          subtleBackground: pageBackground,
          borderColor: colorScheme.outline,
          cardShadow: AppElevation.forColorScheme(colorScheme),
        ),
      ],
    );
  }
}

@immutable
class AppSurfaceStyles extends ThemeExtension<AppSurfaceStyles> {
  const AppSurfaceStyles({
    required this.subtleBackground,
    required this.borderColor,
    required this.cardShadow,
  });

  final Color subtleBackground;
  final Color borderColor;
  final List<BoxShadow> cardShadow;

  @override
  AppSurfaceStyles copyWith({
    Color? subtleBackground,
    Color? borderColor,
    List<BoxShadow>? cardShadow,
  }) {
    return AppSurfaceStyles(
      subtleBackground: subtleBackground ?? this.subtleBackground,
      borderColor: borderColor ?? this.borderColor,
      cardShadow: cardShadow ?? this.cardShadow,
    );
  }

  @override
  AppSurfaceStyles lerp(
    covariant ThemeExtension<AppSurfaceStyles>? other,
    double t,
  ) {
    if (other is! AppSurfaceStyles) {
      return this;
    }

    return AppSurfaceStyles(
      subtleBackground: Color.lerp(
        subtleBackground,
        other.subtleBackground,
        t,
      )!,
      borderColor: Color.lerp(borderColor, other.borderColor, t)!,
      cardShadow: t < 0.5 ? cardShadow : other.cardShadow,
    );
  }
}
