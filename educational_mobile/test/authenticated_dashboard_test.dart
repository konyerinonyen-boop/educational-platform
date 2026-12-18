import 'package:educational_mobile/design_system/app_theme.dart';
import 'package:educational_mobile/features/auth/data/models/auth_user.dart';
import 'package:educational_mobile/features/auth/data/repositories/authentication_repository.dart';
import 'package:educational_mobile/features/auth/presentation/screens/authenticated_account_screen.dart';
import 'package:educational_mobile/features/auth/state/auth_controller.dart';
import 'package:educational_mobile/features/auth/state/auth_scope.dart';
import 'package:educational_mobile/features/dashboard/presentation/authenticated_app_shell.dart';
import 'package:educational_mobile/features/dashboard/presentation/dashboard_hero.dart';
import 'package:educational_mobile/features/tutorial_centres/data/models/paginated_result.dart';
import 'package:educational_mobile/features/tutorial_centres/data/models/tutorial_centre.dart';
import 'package:educational_mobile/features/tutorial_centres/data/repositories/tutorial_centre_repository.dart';
import 'package:educational_mobile/features/tutorial_centres/presentation/screens/tutorial_centres_screen.dart';
import 'package:educational_mobile/features/tutorial_centres/presentation/screens/tutorial_owner_centres_screen.dart';
import 'package:educational_mobile/features/tutorial_centres/state/tutorial_centre_controller.dart';
import 'package:educational_mobile/features/tutorial_centres/state/tutorial_centre_scope.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

AuthUser _user() {
  return AuthUser(
    id: 8,
    name: 'Ada Lovelace',
    firstName: 'Ada',
    lastName: 'Lovelace',
    email: 'ada@example.test',
    roles: const ['student', 'profession', 'tutorial_owner', 'tutorial_staff'],
    emailVerifiedAt: DateTime.utc(2026, 12, 8),
    ownedTutorials: const [
      OwnedTutorial(
        id: 3,
        name: 'Lakeside Academy',
        slug: 'lakeside-academy',
        status: 'active',
      ),
      OwnedTutorial(
        id: 4,
        name: 'Bright Futures Centre',
        slug: 'bright-futures-centre',
        status: 'pending',
      ),
    ],
    tutorialMemberships: const [
      AuthTutorialMembership(
        tutorialId: 11,
        tutorialName: 'Math Hub',
        role: 'student',
        status: 'pending',
      ),
      AuthTutorialMembership(
        tutorialId: 12,
        tutorialName: 'Science House',
        role: 'student',
        status: 'active',
      ),
      AuthTutorialMembership(
        tutorialId: 13,
        tutorialName: 'Teacher Collective',
        role: 'teacher',
        status: 'active',
      ),
      AuthTutorialMembership(
        tutorialId: 14,
        tutorialName: 'Operations Centre',
        role: 'tutorial_staff',
        status: 'active',
      ),
    ],
  );
}

Future<void> _pumpShell(WidgetTester tester, AuthUser user) async {
  final AuthController auth = AuthController(_StubRepository());
  addTearDown(auth.dispose);
  final TutorialCentreController centres = TutorialCentreController(
    _StubTutorialCentreRepository(),
  );
  addTearDown(centres.dispose);

  await tester.pumpWidget(
    AuthScope(
      controller: auth,
      child: TutorialCentreScope(
        controller: centres,
        child: MaterialApp(
          theme: AppTheme.light,
          home: AuthenticatedAppShell(user: user),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _StubRepository implements AuthenticationRepository {
  @override
  Future<AuthUser> restoreSession() async => _user();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    '${invocation.memberName} is not used by this test.',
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
    '${invocation.memberName} is not used by this test.',
  );
}

void main() {
  testWidgets('owner dashboard is the default and uses real centre data', (
    tester,
  ) async {
    await _pumpShell(tester, _user());

    expect(find.text('AXORA'), findsOneWidget);
    expect(find.text('Grow your education business'), findsOneWidget);
    expect(find.text('Lakeside Academy'), findsWidgets);
    expect(find.text('Bright Futures Centre'), findsNothing);
    expect(find.text('More insights are on the way'), findsOneWidget);
    expect(find.text('Revenue'), findsNothing);
  });

  testWidgets('role and tutorial context can be switched', (tester) async {
    await _pumpShell(tester, _user());

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student').last);
    await tester.pumpAndSettle();

    expect(find.text('Keep moving toward your goals'), findsOneWidget);
    expect(find.text('Math Hub'), findsWidgets);
    expect(find.text('Science House'), findsNothing);
    expect(
      find.text('Your request is waiting for centre approval.'),
      findsOneWidget,
    );

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Science House').last);
    await tester.pumpAndSettle();

    expect(find.text('Science House'), findsWidgets);
    expect(find.text('Math Hub'), findsNothing);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profession').last);
    await tester.pumpAndSettle();

    expect(find.text('Build your career in education'), findsOneWidget);
    expect(find.text('Professional profile'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tutorial Staff').last);
    await tester.pumpAndSettle();

    expect(find.text('Support your learning community'), findsOneWidget);
    expect(find.text('Your centre affiliations'), findsOneWidget);
    expect(find.text('Operations Centre'), findsOneWidget);
  });

  testWidgets('account and tutorial centre destinations stay available', (
    tester,
  ) async {
    await _pumpShell(tester, _user());

    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(find.byType(TutorialCentresScreen), findsOneWidget);

    await tester.tap(find.text('My centres'));
    await tester.pumpAndSettle();
    expect(find.byType(TutorialOwnerCentresScreen), findsOneWidget);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.byType(AuthenticatedAccountScreen), findsOneWidget);
  });

  testWidgets('dashboard hero falls back when a local image is missing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: DashboardHero(
            imageAsset: 'assets/images/dashboard/missing.webp',
            title: 'Test dashboard',
            subtitle: 'Fallback stays local.',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test dashboard'), findsOneWidget);
    expect(find.byIcon(Icons.school_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
