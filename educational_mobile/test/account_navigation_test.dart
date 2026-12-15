import 'package:educational_mobile/design_system/design_system.dart';
import 'package:educational_mobile/features/auth/data/models/auth_user.dart';
import 'package:educational_mobile/features/auth/data/repositories/authentication_repository.dart';
import 'package:educational_mobile/features/auth/presentation/screens/authenticated_account_screen.dart';
import 'package:educational_mobile/features/auth/state/auth_controller.dart';
import 'package:educational_mobile/features/auth/state/auth_scope.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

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

Future<void> _pumpAccount(WidgetTester tester, AuthUser user) async {
  final AuthController auth = AuthController(_StubRepository(user));
  addTearDown(auth.dispose);

  await tester.pumpWidget(
    AuthScope(
      controller: auth,
      child: MaterialApp(
        theme: AppTheme.light,
        home: AuthenticatedAccountScreen(user: user),
      ),
    ),
  );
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
    await _pumpAccount(tester, _user(roles: ['tutorial_owner']));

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

    expect(find.text('Ada Academy'), findsOneWidget);
    expect(find.text('Math Hub'), findsOneWidget);
    expect(find.textContaining('pending'), findsWidgets);
  });
}
