import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../data/models/auth_user.dart';
import '../data/repositories/authentication_repository.dart';
import 'auth_state.dart';

class AuthController extends ChangeNotifier {
  AuthController(this._repository);

  final AuthenticationRepository _repository;
  AuthState _state = const AuthState();
  AuthState get state => _state;
  bool _isDisposed = false;

  Future<void> initialize() async {
    if (_state.isLoading) {
      return;
    }

    _beginRequest();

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
    _beginRequest();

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
      _handleFailure(error);
    } on NetworkException catch (error) {
      _handleFailure(error);
    } on Object catch (error) {
      _handleFailure(error);
    }

    return false;
  }

  Future<bool> login({required String email, required String password}) async {
    _beginRequest();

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
      _handleFailure(error);
    } on NetworkException catch (error) {
      _handleFailure(error);
    } on Object catch (error) {
      _handleFailure(error);
    }

    return false;
  }

  Future<void> logout() async {
    _beginRequest();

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
    _beginRequest();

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
        return;
      }

      _handleFailure(error);
    } on NetworkException catch (error) {
      _handleFailure(error);
    } on Object catch (error) {
      _handleFailure(error);
    }
  }

  Future<void> resendVerificationNotification() async {
    _beginRequest();

    try {
      await _repository.resendVerificationNotification();
      _update(
        _state.copyWith(
          isLoading: false,
          clearError: true,
          noticeMessage: 'Verification email sent.',
          noticeType: AuthNoticeType.success,
          fieldErrors: const {},
        ),
      );
    } on ApiException catch (error) {
      if (error.isUnauthorized && _state.isAuthenticated) {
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
        return;
      }

      _handleFailure(error);
    } on NetworkException catch (error) {
      _handleFailure(error);
    } on Object catch (error) {
      _handleFailure(error);
    }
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

  void _beginRequest() {
    _update(
      _state.copyWith(
        isLoading: true,
        clearError: true,
        clearNotice: true,
        fieldErrors: const {},
      ),
    );
  }

  Future<bool> _clearLocalSession() async {
    try {
      await _repository.clearToken();
      return true;
    } on Object {
      return false;
    }
  }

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

  void _handleFailure(Object error) {
    final String message;
    final Map<String, List<String>> fieldErrors;

    if (error is ApiException) {
      message = error.safeMessage;
      fieldErrors = error.fieldErrors;
    } else if (error is NetworkException) {
      message = error.message;
      fieldErrors = const {};
    } else {
      message = 'Something went wrong. Please try again.';
      fieldErrors = const {};
    }

    _update(
      _state.copyWith(
        isLoading: false,
        errorMessage: message,
        fieldErrors: fieldErrors,
      ),
    );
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
    super.dispose();
  }
}
