import 'package:material_ui/material_ui.dart';

import '../tokens/app_breakpoints.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';
import 'app_button.dart';

abstract final class AppOverlay {
  static Future<T?> showDialog<T>({
    required BuildContext context,
    required String title,
    required String message,
    required String confirmLabel,
    VoidCallback? onConfirm,
    String? cancelLabel,
    VoidCallback? onCancel,
    bool isDestructive = false,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: cancelLabel != null,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, _, _) {
        final Widget dialog = Dialog(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(dialogContext).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message,
                  style: Theme.of(dialogContext).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xl),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (cancelLabel != null)
                      AppButton(
                        label: cancelLabel,
                        variant: AppButtonVariant.text,
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          onCancel?.call();
                        },
                      ),
                    AppButton(
                      label: confirmLabel,
                      variant: isDestructive
                          ? AppButtonVariant.danger
                          : AppButtonVariant.primary,
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                        onConfirm?.call();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: dialog,
          ),
        );
      },
    );
  }

  static Future<T?> showBottomSheet<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool isScrollControlled = false,
  }) {
    final double width = MediaQuery.sizeOf(context).width;

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxWidth: width >= AppBreakpoints.compact ? 560 : width,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: builder(sheetContext),
      ),
    );
  }
}
