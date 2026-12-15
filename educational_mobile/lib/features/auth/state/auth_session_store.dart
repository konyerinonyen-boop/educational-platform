import '../data/repositories/authentication_repository.dart';

/// Clears the locally stored session token without touching repository state.
/// Used after expired sessions and logout failures so the device never keeps
/// a token the server no longer accepts.
class AuthSessionStore {
  const AuthSessionStore(this._repository);

  final AuthenticationRepository _repository;

  /// Returns true when the token was cleared successfully.
  Future<bool> clearLocalSession() async {
    try {
      await _repository.clearToken();
      return true;
    } on Object {
      return false;
    }
  }
}
