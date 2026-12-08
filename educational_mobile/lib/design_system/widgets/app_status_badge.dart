import 'package:material_ui/material_ui.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';

enum AppStatusTone { neutral, info, success, warning, error }

class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({
    required this.label,
    this.tone = AppStatusTone.neutral,
    this.icon,
    super.key,
  });

  final String label;
  final AppStatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final (Color foreground, Color background) = switch (tone) {
      AppStatusTone.neutral => (
        Theme.of(context).colorScheme.onSurfaceVariant,
        Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
      AppStatusTone.info =>
        isDark
            ? (AppColors.darkInfo, AppColors.darkInfoSurface)
            : (AppColors.info, AppColors.infoSurface),
      AppStatusTone.success =>
        isDark
            ? (AppColors.darkSuccess, AppColors.darkSuccessSurface)
            : (AppColors.success, AppColors.successSurface),
      AppStatusTone.warning =>
        isDark
            ? (AppColors.darkWarning, AppColors.darkWarningSurface)
            : (AppColors.warning, AppColors.warningSurface),
      AppStatusTone.error =>
        isDark
            ? (AppColors.darkError, AppColors.darkErrorSurface)
            : (AppColors.error, AppColors.errorSurface),
    };

    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: foreground),
              const SizedBox(width: AppSpacing.xs),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: foreground),
            ),
          ],
        ),
      ),
    );
  }
}
