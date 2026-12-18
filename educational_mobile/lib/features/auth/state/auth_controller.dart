import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../data/models/auth_user.dart';
import '../data/models/tutorial_invitation.dart';
import '../data/repositories/authentication_repository.dart';
import '../data/repositories/tutorial_invitation_repository.dart';
import '../data/services/google_identity_provider.dart';
import 'auth_failure_handler.dart';
import 'auth_operations.dart';
import 'auth_session_store.dart';
import 'auth_state.dart';
import 'google_identity_coordinator.dart';
import 'tutorial_invitation_coordinator.dart';

/// Lightweight authentication coordinator.
///
/// State lives here; the operational details are delegated:
///  - [AuthOperations]: request lifecycle, failure mapping, expired sessions.
///  - [AuthSessionStore]: local token cleanup.
///  - [GoogleIdentityCoordinator]: Google sign-in lifecycle.
///  - [TutorialInvitationCoordinator]: invitation preview/acceptance.
class AuthController extends ChangeNotifier {
  AuthController(
    this._repository, {
    GoogleIdentityProvider? googleIdentityProvider,
    this.tutorialInvitationRepository,
  }) : _google = GoogleIdentityCoordinator(provider: googleIdentityProvider),
       _sessionStore = AuthSessionStore(_repository),
       _operations = AuthOperations(
         _repository,
         const AuthFailureHandler(),
         AuthSessionStore(_repository),
       ) {
    _operations.attach(update: _update, readState: () => _state);
    _invitationCoordinator = TutorialInvitationCoordinator(
      _resolveInvitationRepository(),
      refreshUser,
    );
  }

  final AuthenticationRepository _repository;
  final GoogleIdentityCoordinator _google;
  final AuthSessionStore _sessionStore;
  final AuthOperations _operations;
  late final TutorialInvitationCoordinator _invitationCoordinator;
  final TutorialInvitationRepository? tutorialInvitationRepository;
  AuthState _state = const AuthState();
  bool _isDisposed = false;

  AuthState get state => _state;

  Stream<String> get webGoogleIdTokens => _google.webIdTokens;

  Future<void> initializeGoogleIdentity() => _google.initialize();

  Future<String?> authenticateWithGoogle() => _google.signIn();

  Future<void> initialize() async {
    if (_state.isLoading) {
      return;
    }

    _operations.beginRequest();

    try {
      final AuthUser user = await _repository.restoreSession();
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          user: user,
          clearRegistration: true,
        ),
      );
    } on ApiException catch (error) {
      final bool tokenCleared =
          !error.isUnauthorized || await _clearLocalSession();
      final bool hasNoSession = error.isMissingSession;

      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearUser: true,
          errorMessage: hasNoSession
              ? null
              : error.isUnauthorized && !tokenCleared
              ? 'Your saved session expired, but could not be cleared. Please sign in again.'
              : error.isUnauthorized
              ? 'Your session expired. Please sign in again.'
              : error.safeMessage,
          fieldErrors: const {},
          clearError: hasNoSession,
        ),
      );
    } on NetworkException catch (error) {
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearUser: true,
          errorMessage: error.message,
        ),
      );
    } on Object {
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearUser: true,
          errorMessage: 'We could not restore your session. Please try again.',
        ),
      );
    }
  }

  Future<bool> register(Map<String, dynamic> attributes) async {
    _operations.beginRequest();

    try {
      final AuthUser user = await _repository.register(attributes);
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          registrationEmail: user.email,
          clearUser: true,
          clearError: true,
          noticeMessage:
              'Your account was created. Verify your email to continue.',
          noticeType: AuthNoticeType.success,
          fieldErrors: const {},
        ),
      );
      return true;
    } on ApiException catch (error) {
      _operations.handleFailure(error);
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(
        StateError('Registration could not be completed.'),
      );
    }

    return false;
  }

  Future<bool> login({required String email, required String password}) async {
    _operations.beginRequest();

    try {
      final AuthUser user = await _repository.login(
        email: email,
        password: password,
      );
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          user: user,
          clearRegistration: true,
          clearError: true,
          clearNotice: true,
          fieldErrors: const {},
        ),
      );
      return true;
    } on ApiException catch (error) {
      _operations.handleFailure(error);
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(StateError('Sign in could not be completed.'));
    }

    return false;
  }

  Future<bool> loginWithGoogle(String idToken) async {
    _operations.beginRequest();

    try {
      final AuthUser user = await _repository.loginWithGoogle(idToken);
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          user: user,
          clearRegistration: true,
          clearError: true,
          clearNotice: true,
          fieldErrors: const {},
        ),
      );
      return true;
    } on ApiException catch (error) {
      _operations.handleFailure(
        error.isUnauthorized
            ? 'Google sign-in could not be verified. Please try again.'
            : error,
      );
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(
        StateError('Google sign-in could not be completed.'),
      );
    }

    return false;
  }

  Future<bool> linkGoogleAccount(String idToken) async {
    _operations.beginRequest();

    try {
      final AuthUser user = await _repository.linkGoogle(idToken);
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          user: user,
          clearError: true,
          fieldErrors: const {},
          noticeMessage: 'Google account linked successfully.',
          noticeType: AuthNoticeType.success,
        ),
      );
      return true;
    } on ApiException catch (error) {
      await _handleUnauthorizedOrFailure(error);
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(StateError('Google account linking failed.'));
    }

    return false;
  }

  Future<bool> completeOnboarding(Map<String, dynamic> attributes) async {
    _operations.beginRequest();

    try {
      final AuthUser user = await _repository.completeOnboarding(attributes);
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          user: user,
          clearError: true,
          fieldErrors: const {},
          noticeMessage: 'Your account setup is complete.',
          noticeType: AuthNoticeType.success,
        ),
      );
      return true;
    } on ApiException catch (error) {
      await _handleUnauthorizedOrFailure(error);
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(
        StateError('Account setup could not be completed.'),
      );
    }

    return false;
  }

  Future<bool> requestPasswordReset(String email) async {
    _operations.beginRequest();

    try {
      await _repository.forgotPassword(email);

      _update(
        _state.copyWith(
          isLoading: false,
          clearError: true,
          noticeMessage: 'If an account exists for that email, a password reset code has been sent.',
          noticeType: AuthNoticeType.success,
        ),
      );

      return true;
    } on ApiException catch (error) {
      _operations.handleFailure(error);
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(
        StateError('Password reset could not be requested.'),
      );
    }

    return false;
  }

  Future<bool> resetPassword({
    required String email,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) async {
    _operations.beginRequest();

    try {
      await _repository.resetPassword(
        email: email,
        code: code,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
      _update(
        _state.copyWith(
          isLoading: false,
          clearError: true,
          noticeMessage:
              'Your password has been reset. Sign in with your new password.',
          noticeType: AuthNoticeType.success,
        ),
      );
      return true;
    } on ApiException catch (error) {
      _operations.handleFailure(error);
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(
        StateError('Password reset could not be completed.'),
      );
    }

    return false;
  }

  Future<bool> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    _operations.beginRequest();

    try {
      await _repository.verifyEmailCode(email: email, code: code);
      _update(
        _state.copyWith(
          isLoading: false,
          clearError: true,
          noticeMessage: 'Your email address has been verified.',
          noticeType: AuthNoticeType.success,
          fieldErrors: const {},
        ),
      );
      return true;
    } on ApiException catch (error) {
      _operations.handleFailure(error);
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(
        StateError('Email verification could not be completed.'),
      );
    }

    return false;
  }

  Future<void> resendVerificationCode(String email) async {
    _operations.beginRequest();

    try {
      await _repository.resendVerificationCode(email);
      _update(
        _state.copyWith(
          isLoading: false,
          clearError: true,
          noticeMessage:
              'If the account requires verification, a new code has been sent.',
          noticeType: AuthNoticeType.success,
          fieldErrors: const {},
        ),
      );
    } on ApiException catch (error) {
      _operations.handleFailure(error);
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(
        StateError('A verification code could not be sent.'),
      );
    }
  }

  Future<void> logout() async {
    _operations.beginRequest();

    try {
      await _repository.logout();
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearUser: true,
          clearRegistration: true,
          clearError: true,
          noticeMessage: 'You have signed out.',
          noticeType: AuthNoticeType.success,
          fieldErrors: const {},
        ),
      );
    } on ApiException catch (error) {
      final bool tokenCleared = await _clearLocalSession();
      _finishLogoutFailure(
        tokenCleared
            ? error.isUnauthorized
                  ? 'Your session expired. You have been signed out.'
                  : 'You were signed out on this device. ${error.safeMessage}'
            : 'Could not securely clear your saved session. Please try again.',
      );
    } on NetworkException catch (error) {
      final bool tokenCleared = await _clearLocalSession();
      _finishLogoutFailure(
        tokenCleared
            ? 'You were signed out on this device, but the service could not revoke your token. ${error.message}'
            : 'Could not securely clear your saved session. Please try again.',
      );
    } on Object {
      final bool tokenCleared = await _clearLocalSession();
      _finishLogoutFailure(
        tokenCleared
            ? 'You were signed out on this device, but the service could not revoke your token. Please try again.'
            : 'Could not securely clear your saved session. Please try again.',
      );
    }
  }

  Future<void> refreshUser() async {
    _operations.beginRequest();

    try {
      final AuthUser user = await _repository.refreshUser();
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          user: user,
          clearError: true,
          fieldErrors: const {},
        ),
      );
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _handleExpiredSession();
      } else {
        _operations.handleFailure(error);
      }
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(
        StateError('Your account could not be refreshed.'),
      );
    }
  }

  Future<TutorialInvitation> previewInvitation(String token) {
    return _invitationCoordinator.preview(token);
  }

  Future<bool> acceptInvitation(String token) async {
    _operations.beginRequest();

    try {
      final AcceptedTutorialMembership? membership =
          await _invitationCoordinator.accept(token);
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearError: true,
          fieldErrors: const {},
          noticeMessage: 'You joined ${membership!.tutorialName}.',
          noticeType: AuthNoticeType.success,
        ),
      );
      return true;
    } on ApiException catch (error) {
      await _handleUnauthorizedOrFailure(
        error,
        failureOverride: error.fieldErrors['invitation']?.first ?? error,
      );
    } on NetworkException catch (error) {
      _operations.handleFailure(error);
    } on Object {
      _operations.handleFailure(
        StateError('The invitation could not be accepted.'),
      );
    }

    return false;
  }

  void clearRegistration() {
    _update(
      _state.copyWith(
        clearRegistration: true,
        clearError: true,
        clearNotice: true,
        fieldErrors: const {},
      ),
    );
  }

  void dismissMessages() {
    _update(
      _state.copyWith(
        clearError: true,
        clearNotice: true,
        fieldErrors: const {},
      ),
    );
  }

  void showNotice(
    String message, {
    AuthNoticeType type = AuthNoticeType.information,
  }) {
    _update(
      _state.copyWith(
        noticeMessage: message,
        noticeType: type,
        clearError: true,
      ),
    );
  }

  void showError(String message) {
    _update(_state.copyWith(errorMessage: message, clearNotice: true));
  }

  Future<void> _handleUnauthorizedOrFailure(
    ApiException error, {
    Object? failureOverride,
  }) async {
    if (error.isUnauthorized) {
      await _handleExpiredSession();
    } else {
      _operations.handleFailure(failureOverride ?? error);
    }
  }

  Future<void> _handleExpiredSession() async {
    final bool tokenCleared = await _clearLocalSession();
    _update(
      _state.copyWith(
        isInitialized: true,
        isLoading: false,
        clearUser: true,
        errorMessage: tokenCleared
            ? 'Your session expired. Please sign in again.'
            : 'Your session expired, but could not be cleared. Please sign in again.',
      ),
    );
  }

  Future<bool> _clearLocalSession() => _sessionStore.clearLocalSession();

  void _finishLogoutFailure(String message) {
    _update(
      _state.copyWith(
        isInitialized: true,
        isLoading: false,
        clearUser: true,
        clearRegistration: true,
        errorMessage: message,
        fieldErrors: const {},
      ),
    );
  }

  TutorialInvitationRepository _resolveInvitationRepository() {
    final TutorialInvitationRepository? repository =
        tutorialInvitationRepository;
    if (repository != null) {
      return repository;
    }

    return _DelegatingTutorialInvitationRepository(this);
  }

  void _update(AuthState state) {
    _state = state;
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_google.dispose());
    super.dispose();
  }
}

/// Fallback used when no explicit invitation repository was injected but the
/// main repository itself implements the invitation contract.
class _DelegatingTutorialInvitationRepository
    implements TutorialInvitationRepository {
  const _DelegatingTutorialInvitationRepository(AuthController controller)
    : _controller = controller;

  final AuthController _controller;

  @override
  Future<TutorialInvitation> preview(String token) {
    final TutorialInvitationRepository? repository =
        _controller.tutorialInvitationRepository;
    if (repository == null) {
      throw StateError('Tutorial invitation service is not configured.');
    }

    return repository.preview(token);
  }

  @override
  Future<AcceptedTutorialMembership> accept(String token) {
    final TutorialInvitationRepository? repository =
        _controller.tutorialInvitationRepository;
    if (repository == null) {
      throw StateError('Tutorial invitation service is not configured.');
    }

    return repository.accept(token);
  }

  Future<String?> verifyPasswordResetCode({
    required String email,
    required String code,
  }) async {
    _beginRequest();

    try {
      final String resetToken = await _repository.verifyPasswordResetCode(
        email: email,
        code: code,
      );

      _setState(
        _state.copyWith(isLoading: false, clearError: true, clearNotice: true),
      );

      return resetToken;
    } catch (error) {
      _handleError(error);
      return null;
    }
  }

  Future<bool> completePasswordReset({
    required String email,
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  }) async {
    _beginRequest();

    try {
      await _repository.resetPassword(
        email: email,
        resetToken: resetToken,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );

      _setState(
        _state.copyWith(
          isLoading: false,
          clearError: true,
          noticeMessage: 'Your password has been updated successfully.',
          noticeType: AuthNoticeType.success,
        ),
      );

      return true;
    } catch (error) {
      _handleError(error);
      return false;
    }
  }
}
