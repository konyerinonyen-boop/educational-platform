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

    _update(
      _state.copyWith(isLoading: true, clearError: true, clearNotice: true),
    );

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
      if (error.isUnauthorized) {
        await _repository.clearToken();
      }

      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearUser: true,
          errorMessage: error.message == 'No saved session was found.'
              ? null
              : error.message,
          fieldErrors: error.fieldErrors,
          clearError: error.message == 'No saved session was found.',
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
    } catch (error) {
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearUser: true,
          errorMessage: 'Could not restore your saved session: $error',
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
          clearNotice: true,
          fieldErrors: const {},
        ),
      );

      return true;
    } on ApiException catch (error) {
      _handleFailure(error);
    } on NetworkException catch (error) {
      _handleFailure(error);
    } on FormatException catch (error) {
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
    } on FormatException catch (error) {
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
          fieldErrors: const {},
        ),
      );
    } on ApiException catch (error) {
      await _clearLocalSession();
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearUser: true,
          clearRegistration: true,
          errorMessage: error.isUnauthorized
              ? 'Your session expired. You have been signed out.'
              : 'You were signed out on this device, but the server could not revoke the token: ${error.message}',
          fieldErrors: error.fieldErrors,
        ),
      );
    } on NetworkException catch (error) {
      await _clearLocalSession();
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearUser: true,
          clearRegistration: true,
          errorMessage:
              'You were signed out on this device, but the server could not revoke the token: ${error.message}',
        ),
      );
    } on Exception catch (error) {
      await _clearLocalSession();
      _update(
        _state.copyWith(
          isInitialized: true,
          isLoading: false,
          clearUser: true,
          clearRegistration: true,
          errorMessage: 'Could not complete sign out: $error',
        ),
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
        await _clearLocalSession();
        _update(
          _state.copyWith(
            isInitialized: true,
            isLoading: false,
            clearUser: true,
            errorMessage: 'Your session expired. Please sign in again.',
          ),
        );
        return;
      }

      _handleFailure(error);
    } on NetworkException catch (error) {
      _handleFailure(error);
    } on FormatException catch (error) {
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
          fieldErrors: const {},
        ),
      );
    } on ApiException catch (error) {
      if (error.isUnauthorized && _state.isAuthenticated) {
        await _clearLocalSession();
        _update(
          _state.copyWith(
            isInitialized: true,
            isLoading: false,
            clearUser: true,
            errorMessage: 'Your session expired. Please sign in again.',
          ),
        );
        return;
      }

      _handleFailure(error);
    } on NetworkException catch (error) {
      _handleFailure(error);
    } on FormatException catch (error) {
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

  void showNotice(String message) {
    _update(_state.copyWith(noticeMessage: message, clearError: true));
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

  Future<void> _clearLocalSession() async {
    try {
      await _repository.clearToken();
    } on Exception catch (error) {
      _update(
        _state.copyWith(
          errorMessage: 'Could not clear the saved session: $error',
        ),
      );
    }
  }

  void _handleFailure(Object error) {
    final String message;
    final Map<String, List<String>> fieldErrors;

    if (error is ApiException) {
      message = error.message;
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
