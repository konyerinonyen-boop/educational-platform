import '../data/models/auth_user.dart';
import '../data/repositories/authentication_repository.dart';
import 'auth_failure_handler.dart';
import 'auth_session_store.dart';
import 'auth_state.dart';

/// Signature used to apply a state transition on the owning controller.
typedef AuthStateUpdate = void Function(AuthState state);

/// Shared plumbing for authentication operations: request lifecycle, failure
/// mapping and expired-session recovery. One instance per controller keeps
/// behaviour identical across login, registration and onboarding flows.
class AuthOperations {
  AuthOperations(
    AuthenticationRepository repository,
    this._failureHandler,
    this._sessionStore,
  ) : _repository = repository;

  final AuthenticationRepository _repository;
  final AuthFailureHandler _failureHandler;
  final AuthSessionStore _sessionStore;

  AuthenticationRepository get repository => _repository;

  AuthStateUpdate? _update;
  AuthState Function() _state = () => const AuthState();

  /// Binds the operation helper to the live controller state.
  void attach({
    required AuthStateUpdate update,
    required AuthState Function() readState,
  }) {
    _update = update;
    _state = readState;
  }

  void beginRequest() {
    _update!(
      _state().copyWith(
        isLoading: true,
        clearError: true,
        clearNotice: true,
        fieldErrors: const {},
      ),
    );
  }

  void handleFailure(Object error) {
    _update!(
      _state().copyWith(
        isLoading: false,
        errorMessage: _failureHandler.message(error),
        fieldErrors: _failureHandler.fieldErrors(error),
      ),
    );
  }

  Future<void> handleExpiredSession() async {
    final bool tokenCleared = await clearLocalSession();
    _update!(
      _state().copyWith(
        isInitialized: true,
        isLoading: false,
        clearUser: true,
        errorMessage: tokenCleared
            ? 'Your session expired. Please sign in again.'
            : 'Your session expired, but could not be cleared. Please sign in again.',
      ),
    );
  }

  Future<bool> clearLocalSession() => _sessionStore.clearLocalSession();

  Future<AuthUser> refreshUserFromRepository() => _repository.refreshUser();
}
