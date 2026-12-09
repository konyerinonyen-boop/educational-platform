import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

class AuthPageScaffold extends StatelessWidget {
  const AuthPageScaffold({
    required this.title,
    required this.child,
    this.maxWidth = 560,
    this.showBackButton = true,
    this.centerContent = false,
    super.key,
  });

  final String title;
  final Widget child;
  final double maxWidth;
  final bool showBackButton;
  final bool centerContent;

  @override
  Widget build(BuildContext context) {
    final Widget content = AppResponsiveContent(
      maxWidth: maxWidth,
      child: centerContent
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: child,
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: child,
            ),
    );

    return Scaffold(
      appBar: AppBar(
        leading: showBackButton && Navigator.of(context).canPop()
            ? IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              )
            : null,
        title: Text(title),
      ),
      body: SafeArea(
        top: false,
        child: centerContent
            ? content
            : Align(alignment: Alignment.topCenter, child: content),
      ),
    );
  }
}

class AuthMessageBanner extends StatelessWidget {
  const AuthMessageBanner({
    required this.message,
    this.isError = true,
    super.key,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color foreground = isError
        ? theme.colorScheme.error
        : AppColors.success;
    final Color background = isError
        ? theme.colorScheme.errorContainer
        : AppColors.successSurface;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            color: foreground,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class AuthBrandMark extends StatelessWidget {
  const AuthBrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: const Icon(
            Icons.auto_stories_rounded,
            color: Colors.white,
            size: 23,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text('EduPlatform', style: theme.textTheme.titleLarge),
      ],
    );
  }
}
