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
