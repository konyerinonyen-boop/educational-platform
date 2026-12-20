
import 'package:educational_mobile/features/auth/data/models/auth_user.dart';
import 'package:educational_mobile/features/auth/data/repositories/authentication_repository.dart';
import 'package:educational_mobile/features/auth/state/auth_controller.dart';
import 'package:educational_mobile/features/auth/state/auth_state.dart';
import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('restored profession role opens the profession dashboard', (
    tester,
  ) async {
    final AuthController controller = AuthController(
      _FakeAuthenticationRepository(user: _teacherUser),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('AXORA'), findsOneWidget);
    expect(find.text('Welcome back, Ada'), findsOneWidget);
    expect(find.text('Build your career in education'), findsOneWidget);
    expect(find.text('Professional profile'), findsOneWidget);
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
    expect(find.text('Profession'), findsOneWidget);
    expect(find.text('Tutorial owner'), findsOneWidget);
    expect(find.textContaining('server-issued invitation'), findsOneWidget);
  });

  testWidgets('Google accounts are routed to account onboarding', (
    tester,
  ) async {
    final AuthController controller = AuthController(
      _FakeAuthenticationRepository(user: _googleUser),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Complete your account'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Profession'), findsOneWidget);
    expect(find.text('Tutorial owner'), findsOneWidget);
  });

  testWidgets('authentication errors use one app-level popup', (tester) async {
    final AuthController controller = AuthController(
      _FakeAuthenticationRepository(
        loginError: const ApiException(
          statusCode: 401,
          message:
              'Your sign-in details are incorrect or your session has expired. Please sign in again.',
        ),
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await controller.login(email: 'ada@example.test', password: 'bad-password');
    await tester.pump();

    expect(find.byKey(const ValueKey('app-feedback-error')), findsOneWidget);
    expect(
      find.text(
        'Your sign-in details are incorrect or your session has expired. Please sign in again.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('exception'), findsNothing);

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-feedback-error')), findsNothing);
  });

  test(
    'unexpected registration failures reset loading without exposing details',
    () async {
      final AuthController controller = AuthController(
        _FakeAuthenticationRepository(
          registerError: StateError('SQLSTATE secret database path'),
        ),
      );

      final bool registered = await controller.register(const {});

      expect(registered, isFalse);
      expect(controller.state.isLoading, isFalse);
      expect(
        controller.state.errorMessage,
        'Something went wrong. Please try again.',
      );
      expect(controller.state.errorMessage, isNot(contains('SQLSTATE')));

      controller.dispose();
    },
  );

  test(
    'unexpected login failures reset loading without exposing details',
    () async {
      final AuthController controller = AuthController(
        _FakeAuthenticationRepository(
          loginError: StateError('SQLSTATE secret database path'),
        ),
      );

      final bool loggedIn = await controller.login(
        email: 'ada@example.test',
        password: 'bad-password',
      );

      expect(loggedIn, isFalse);
      expect(controller.state.isLoading, isFalse);
      expect(
        controller.state.errorMessage,
        'Something went wrong. Please try again.',
      );
      expect(controller.state.errorMessage, isNot(contains('SQLSTATE')));

      controller.dispose();
    },
  );

  test(
    'unexpected onboarding errors clear loading without revealing details',
    () async {
      final AuthController controller = AuthController(
        _FakeAuthenticationRepository(
          onboardingError: StateError('database password should not escape'),
        ),
      );

      final bool completed = await controller.completeOnboarding({
        'account_type': 'profession',
      });

      expect(completed, isFalse);
      expect(controller.state.isLoading, isFalse);
      expect(
        controller.state.errorMessage,
        'Something went wrong. Please try again.',
      );

      controller.dispose();
    },
  );

  test(
    'Google login sends the ID token to the repository and updates auth state',
    () async {
      final _FakeAuthenticationRepository repository =
          _FakeAuthenticationRepository(user: _googleUser);
      final AuthController controller = AuthController(repository);

      final bool signedIn = await controller.loginWithGoogle(
        'verified-id-token',
      );

      expect(signedIn, isTrue);
      expect(repository.lastGoogleIdToken, 'verified-id-token');
      expect(controller.state.user?.onboardingRequired, isTrue);
      expect(controller.state.isLoading, isFalse);

      controller.dispose();
    },
  );

  test('401 login failure keeps the session and shows safe guidance', () async {
    final _FakeAuthenticationRepository repository =
        _FakeAuthenticationRepository(
          loginError: const ApiException(
            statusCode: 401,
            message:
                'Your sign-in details are incorrect or your session has expired. Please sign in again.',
          ),
        );

    final AuthController controller = AuthController(repository);

    await controller.login(email: 'ada@example.test', password: 'bad-password');

    expect(controller.state.errorMessage, contains('sign-in details'));
    expect(repository.clearTokenCalls, 0);
    expect(controller.state.isLoading, isFalse);

    controller.dispose();
  });

  test('password reset OTP returns a one-time reset token', () async {
    final _FakeAuthenticationRepository repository =
        _FakeAuthenticationRepository();
    final AuthController controller = AuthController(repository);

    final String? token = await controller.verifyPasswordResetCode(
      email: 'ada@example.test',
      code: '123456',
    );

    expect(token, 'one-time-reset-grant');
    expect(controller.state.isLoading, isFalse);
    expect(controller.state.errorMessage, isNull);

    controller.dispose();
  });

  test('password reset submits the reset token instead of the OTP', () async {
    final _FakeAuthenticationRepository repository =
        _FakeAuthenticationRepository();
    final AuthController controller = AuthController(repository);

    final bool completed = await controller.completePasswordReset(
      email: 'ada@example.test',
      resetToken: 'one-time-reset-grant',
      password: 'new-password',
      passwordConfirmation: 'new-password',
    );

    expect(completed, isTrue);
    expect(repository.lastResetToken, 'one-time-reset-grant');
    expect(controller.state.isLoading, isFalse);
    expect(controller.state.noticeType, AuthNoticeType.success);

    controller.dispose();
  });
}

final AuthUser _teacherUser = AuthUser(
  id: 8,
  name: 'Ada Lovelace',
  firstName: 'Ada',
  lastName: 'Lovelace',
  email: 'ada@example.test',
  roles: ['profession'],
  emailVerifiedAt: DateTime.utc(2026, 12, 8),
);

final AuthUser _googleUser = AuthUser(
  id: 21,
  name: 'Google User',
  firstName: 'Google',
  lastName: 'User',
  email: 'google@example.test',
  roles: const [],
  onboardingRequired: true,
  emailVerifiedAt: DateTime.utc(2026, 12, 8),
);

class _FakeAuthenticationRepository implements AuthenticationRepository {
  _FakeAuthenticationRepository({
    this.user,
    this.registerError,
    this.loginError,
    this.onboardingError,
  });

  final AuthUser? user;
  final Object? registerError;
  final Object? loginError;
  final Object? onboardingError;

  Map<String, dynamic>? lastRegistration;
  String? lastGoogleIdToken;
  String? lastResetToken;
  int clearTokenCalls = 0;

  @override
  Future<AuthUser> register(Map<String, dynamic> attributes) async {
    if (registerError != null) {
      throw registerError!;
    }

    lastRegistration = attributes;
    return user ?? _teacherUser;
  }

  @override
  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    if (loginError != null) {
      throw loginError!;
    }

    return user ?? _teacherUser;
  }

  @override
  Future<AuthUser> loginWithGoogle(String idToken) async {
    lastGoogleIdToken = idToken;
    return user ?? _teacherUser;
  }

  @override
  Future<AuthUser> linkGoogle(String idToken) async {
    return user ?? _teacherUser;
  }

  @override
  Future<AuthUser> completeOnboarding(Map<String, dynamic> attributes) async {
    if (onboardingError != null) {
      throw onboardingError!;
    }

    return user ?? _teacherUser;
  }

  @override
  Future<void> forgotPassword(String email) async {}

  @override
  Future<String> verifyPasswordResetCode({
    required String email,
    required String code,
  }) async {
    return 'one-time-reset-grant';
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  }) async {
    lastResetToken = resetToken;
  }

  @override
  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {}

  @override
  Future<void> resendVerificationCode(String email) async {}

  @override
  Future<AuthUser> restoreSession() async {
    if (user == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'No saved session was found.',
        isMissingSession: true,
      );
    }

    return user!;
  }

  @override
  Future<void> logout() async {}

  @override
  Future<AuthUser> refreshUser() async => user ?? _teacherUser;

  @override
  Future<void> clearToken() async {
    clearTokenCalls++;
  }
}
