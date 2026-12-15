import 'package:educational_mobile/design_system/design_system.dart';
import 'package:educational_mobile/features/auth/data/models/auth_user.dart';
import 'package:educational_mobile/features/auth/data/repositories/authentication_repository.dart';
import 'package:educational_mobile/features/auth/presentation/screens/authenticated_account_screen.dart';
import 'package:educational_mobile/features/auth/state/auth_controller.dart';
import 'package:educational_mobile/features/auth/state/auth_scope.dart';
import 'package:educational_mobile/features/tutorial_centres/data/models/paginated_result.dart';
import 'package:educational_mobile/features/tutorial_centres/data/models/tutorial_centre.dart';
import 'package:educational_mobile/features/tutorial_centres/data/repositories/tutorial_centre_repository.dart';
import 'package:educational_mobile/features/tutorial_centres/presentation/screens/tutorial_centres_screen.dart';
import 'package:educational_mobile/features/tutorial_centres/presentation/screens/tutorial_owner_centres_screen.dart';
import 'package:educational_mobile/features/tutorial_centres/state/tutorial_centre_controller.dart';
import 'package:educational_mobile/features/tutorial_centres/state/tutorial_centre_scope.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

AuthUser _user({
  List<String> roles = const ['student'],
  List<OwnedTutorial> owned = const [],
  List<AuthTutorialMembership> memberships = const [],
}) {
  return AuthUser(
    id: 8,
    name: 'Ada Lovelace',
    firstName: 'Ada',
    lastName: 'Lovelace',
    email: 'ada@example.test',
    roles: roles,
    ownedTutorials: owned,
    tutorialMemberships: memberships,
    emailVerifiedAt: DateTime.utc(2026, 12, 8),
  );
}

Future<AuthController> _pumpAccount(WidgetTester tester, AuthUser user) async {
  final AuthController auth = AuthController(_StubRepository(user));
  addTearDown(auth.dispose);

  final TutorialCentreController tutorialCentreController =
      TutorialCentreController(_StubTutorialCentreRepository());
  addTearDown(tutorialCentreController.dispose);

  await tester.pumpWidget(
    AuthScope(
      controller: auth,
      child: TutorialCentreScope(
        controller: tutorialCentreController,
        child: MaterialApp(
          theme: AppTheme.light,
          home: AuthenticatedAccountScreen(user: user),
        ),
      ),
    ),
  );
  await auth.initialize();
  await tester.pumpAndSettle();

  return auth;
}

Future<void> _tapButton(WidgetTester tester, String label) async {
  final Finder button = find.ancestor(
    of: find.text(label),
    matching: find.byType(AppButton),
  );

  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

class _StubRepository implements AuthenticationRepository {
  _StubRepository(this.user);

  final AuthUser user;

  @override
  Future<AuthUser> restoreSession() async => user;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    '${invocation.memberName} is not used by this stub.',
  );
}

class _StubTutorialCentreRepository implements TutorialCentreRepository {
  @override
  Future<PaginatedResult<TutorialCentre>> browse({int page = 1}) async {
    return PaginatedResult<TutorialCentre>(
      items: const [],
      currentPage: page,
      lastPage: 1,
      perPage: 20,
      total: 0,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    '${invocation.memberName} is not used by this stub.',
  );
}

void main() {
  testWidgets('a new student with no memberships can browse centres', (
    tester,
  ) async {
    await _pumpAccount(tester, _user());

    expect(find.text('Browse tutorial centres'), findsOneWidget);
    expect(find.text('Manage your centres'), findsNothing);
    expect(find.text('Tutorial memberships'), findsNothing);
    expect(find.text('Tutorials you own'), findsNothing);
  });

  testWidgets('a tutorial owner with zero centres can open management', (
    tester,
  ) async {
    await _pumpAccount(tester, _user(roles: const ['tutorial_owner']));
    expect(find.text('Browse tutorial centres'), findsOneWidget);
    expect(find.text('Manage your centres'), findsOneWidget);
  });

  testWidgets('memberships and owned centres render independently', (
    tester,
  ) async {
    await _pumpAccount(
      tester,
      _user(
        roles: const ['tutorial_owner', 'student'],
        owned: const [
          OwnedTutorial(
            id: 4,
            name: 'Ada Academy',
            slug: 'ada-academy',
            status: 'active',
          ),
        ],
        memberships: const [
          AuthTutorialMembership(
            tutorialId: 9,
            tutorialName: 'Math Hub',
            role: 'student',
            status: 'pending',
          ),
        ],
      ),
    );

    await tester.scrollUntilVisible(
      find.text('Ada Academy'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Math Hub'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Ada Academy'), findsOneWidget);
    expect(find.text('Math Hub'), findsOneWidget);
    expect(find.textContaining('pending'), findsWidgets);
  });

  testWidgets('empty collections render the account without errors', (
    tester,
  ) async {
    await _pumpAccount(tester, _user(roles: const <String>[]));

    expect(tester.takeException(), isNull);
    expect(find.text('Hello, Ada'), findsOneWidget);
    expect(find.text('Browse tutorial centres'), findsOneWidget);
    expect(find.text('Tutorial memberships'), findsNothing);
    expect(find.text('Tutorials you own'), findsNothing);
  });

  testWidgets('browse tutorial centres opens the centre directory', (
    tester,
  ) async {
    await _pumpAccount(tester, _user());

    await _tapButton(tester, 'Browse tutorial centres');
    await tester.pumpAndSettle();

    expect(find.byType(TutorialCentresScreen), findsOneWidget);
    expect(find.text('Tutorial centres'), findsOneWidget);
  });

  testWidgets('manage your centres opens the owner management screen', (
    tester,
  ) async {
    await _pumpAccount(tester, _user(roles: ['tutorial_owner']));

    await _tapButton(tester, 'Manage your centres');
    await tester.pumpAndSettle();

    expect(find.byType(TutorialOwnerCentresScreen), findsOneWidget);
    expect(find.text('Owner access required'), findsNothing);
    expect(find.text('Manage your centres'), findsNothing);
  });
}
