import 'package:educational_mobile/design_system/app_theme.dart';
import 'package:educational_mobile/design_system/tokens/app_colors.dart';
import 'package:educational_mobile/design_system/widgets/app_adaptive_scaffold.dart';
import 'package:educational_mobile/design_system/widgets/app_status_badge.dart';
import 'package:educational_mobile/design_system/widgets/app_text_field.dart';
import 'package:educational_mobile/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('light and dark themes share the brand primary color', () {
    expect(AppTheme.light.colorScheme.primary, AppColors.primary);
    expect(AppTheme.dark.colorScheme.primary, AppColors.primary);
    expect(AppTheme.light.brightness, Brightness.light);
    expect(AppTheme.dark.brightness, Brightness.dark);
  });

  testWidgets('design system preview renders and can switch themes', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('A consistent foundation'), findsOneWidget);
    expect(find.text('Brand palette'), findsOneWidget);

    await tester.tap(find.byTooltip('Use dark theme'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Use light theme'), findsOneWidget);
  });

  testWidgets('adaptive scaffold uses bottom navigation on narrow screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_navigationHarness());

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('adaptive scaffold uses a rail on tablet widths', (tester) async {
    tester.view.physicalSize = const Size(800, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_navigationHarness());

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('adaptive scaffold uses a rail on desktop widths', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_navigationHarness());

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('password text field can reveal and conceal its value', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: AppTextField(label: 'Password', isPassword: true)),
      ),
    );

    expect(
      tester.widget<EditableText>(find.byType(EditableText)).obscureText,
      isTrue,
    );

    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<EditableText>(find.byType(EditableText)).obscureText,
      isFalse,
    );
  });

  testWidgets('status badges expose their label to accessibility', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AppStatusBadge(label: 'Completed', tone: AppStatusTone.success),
        ),
      ),
    );

    final Semantics semantics = tester.widget<Semantics>(
      find.descendant(
        of: find.byType(AppStatusBadge),
        matching: find.byType(Semantics),
      ),
    );

    expect(semantics.properties.label, 'Completed');
  });
}

Widget _navigationHarness() {
  const List<NavigationDestination> destinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
    NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
  ];

  return MaterialApp(
    theme: AppTheme.light,
    home: const AppAdaptiveScaffold(
      destinations: destinations,
      selectedIndex: 0,
      onDestinationSelected: _ignoreDestination,
      body: Center(child: Text('Responsive content')),
    ),
  );
}

void _ignoreDestination(int index) {}
