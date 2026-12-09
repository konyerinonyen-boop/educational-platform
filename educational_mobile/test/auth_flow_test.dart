import 'package:educational_mobile/features/auth/data/models/auth_user.dart';
import 'package:educational_mobile/features/auth/data/repositories/authentication_repository.dart';
import 'package:educational_mobile/features/auth/state/auth_controller.dart';
import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('restored teacher role shows account context, not a dashboard', (
    tester,
  ) async {
    final AuthController controller = AuthController(
      _FakeAuthenticationRepository(user: _teacherUser),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Your account'), findsOneWidget);
    expect(find.text('Hello, Ada'), findsOneWidget);
    expect(find.text('Teacher'), findsOneWidget);
    expect(find.textContaining('dashboards are not part'), findsOneWidget);
  });

  testWidgets('welcome flow offers the three server-supported account types', (
    tester,
  ) async {
    final AuthController controller = AuthController(
      _FakeAuthenticationRepository(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Teacher'), findsOneWidget);
    expect(find.text('Tutorial owner'), findsOneWidget);
    expect(find.textContaining('server-issued invitation'), findsOneWidget);
  });
}

final AuthUser _teacherUser = AuthUser(
  id: 8,
  name: 'Ada Lovelace',
  firstName: 'Ada',
  lastName: 'Lovelace',
  email: 'ada@example.test',
  roles: ['teacher'],
  emailVerifiedAt: DateTime.utc(2026, 12, 8),
);

class _FakeAuthenticationRepository implements AuthenticationRepository {
  _FakeAuthenticationRepository({this.user});

  final AuthUser? user;
  Map<String, dynamic>? lastRegistration;

  @override
  Future<AuthUser> register(Map<String, dynamic> attributes) async {
    lastRegistration = attributes;
    return user ?? _teacherUser;
  }

  @override
  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    return user ?? _teacherUser;
  }

  @override
  Future<AuthUser> restoreSession() async {
    if (user == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'No saved session was found.',
      );
    }

    return user!;
  }

  @override
  Future<void> logout() async {}

  @override
  Future<AuthUser> refreshUser() async => user ?? _teacherUser;

  @override
  Future<void> resendVerificationNotification() async {}

  @override
  Future<void> clearToken() async {}
}
