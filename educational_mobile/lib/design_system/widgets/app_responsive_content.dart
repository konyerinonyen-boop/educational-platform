import 'package:material_ui/material_ui.dart';

import '../tokens/app_breakpoints.dart';
import '../tokens/app_spacing.dart';

class AppResponsiveContent extends StatelessWidget {
  const AppResponsiveContent({
    required this.child,
    this.maxWidth = AppBreakpoints.expanded,
    this.compactPadding = AppSpacing.md,
    this.widePadding = AppSpacing.xxl,
    super.key,
  });

  final Widget child;
  final double maxWidth;
  final double compactPadding;
  final double widePadding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double horizontalPadding =
            constraints.maxWidth < AppBreakpoints.compact
            ? compactPadding
            : widePadding;

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
