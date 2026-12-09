import 'package:educational_mobile/design_system/app_theme.dart';
import 'package:educational_mobile/design_system/tokens/app_colors.dart';
import 'package:educational_mobile/design_system/widgets/app_feedback.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('success feedback appears in the shared floating host', (
    tester,
  ) async {
    final AppFeedbackService service = AppFeedbackService();
    addTearDown(service.dispose);

    await tester.pumpWidget(_host(service, AppTheme.light));
    service.showSuccess('Account created', 'Verify your email to continue.');
    await tester.pump();

    expect(find.text('Account created'), findsOneWidget);
    expect(find.text('Verify your email to continue.'), findsOneWidget);
    expect(find.byKey(const ValueKey('app-feedback-success')), findsOneWidget);
    expect(find.byType(IconButton), findsOneWidget);
    expect(
      AppFeedbackScope.of(tester.element(find.text('Application content'))),
      same(service),
    );
  });

  testWidgets('error feedback can be dismissed manually', (tester) async {
    final AppFeedbackService service = AppFeedbackService();
    addTearDown(service.dispose);

    await tester.pumpWidget(_host(service, AppTheme.light));
    service.showError('Sign-in failed', 'Check your email and password.');
    await tester.pump();

    expect(find.byKey(const ValueKey('app-feedback-error')), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();

    expect(find.text('Sign-in failed'), findsNothing);
    expect(service.current, isNull);
  });

  testWidgets('feedback uses semantic colours in light and dark themes', (
    tester,
  ) async {
    final AppFeedbackService service = AppFeedbackService();
    addTearDown(service.dispose);

    for (final (ThemeData theme, Color expectedColor) in [
      (AppTheme.light, AppColors.warning),
      (AppTheme.dark, AppColors.darkWarning),
    ]) {
      service.dismiss();
      await tester.pumpWidget(_host(service, theme));
      service.showWarning(
        'Connection interrupted',
        'Retry when you are online.',
      );
      await tester.pump();

      final Icon icon = tester.widget<Icon>(
        find.byIcon(Icons.warning_amber_rounded),
      );
      expect(icon.color, expectedColor);
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is Semantics &&
              widget.properties.label ==
                  'Warning: Connection interrupted. Retry when you are online.',
        ),
        findsOneWidget,
      );
    }
  });
}

Widget _host(AppFeedbackService service, ThemeData theme) {
  return MaterialApp(
    key: ValueKey(theme.brightness),
    theme: theme,
    home: AppFeedbackHost(
      service: service,
      child: const Scaffold(body: Center(child: Text('Application content'))),
    ),
  );
}
