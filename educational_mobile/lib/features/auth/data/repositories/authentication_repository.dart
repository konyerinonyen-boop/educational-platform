import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/core/storage/token_storage.dart';

import '../models/auth_user.dart';
import '../models/authenticated_session.dart';
import '../services/auth_api_service.dart';

abstract interface class AuthenticationRepository {
  Future<AuthUser> register(Map<String, dynamic> attributes);

  Future<AuthUser> login({required String email, required String password});

  Future<AuthUser> loginWithGoogle(String idToken);

  Future<AuthUser> linkGoogle(String idToken);

  Future<AuthUser> completeOnboarding(Map<String, dynamic> attributes);

  Future<void> forgotPassword(String email);

  Future<void> resetPassword({
    required String email,
    required String token,
    required String password,
    required String passwordConfirmation,
  });

  Future<AuthUser> restoreSession();

  Future<void> logout();

  Future<AuthUser> refreshUser();

  Future<void> resendVerificationNotification();

  Future<void> clearToken();
}

class ApiAuthenticationRepository implements AuthenticationRepository {
  const ApiAuthenticationRepository(this._api, this._tokenStorage);

  final AuthApiService _api;
  final TokenStorage _tokenStorage;

  @override
  Future<AuthUser> register(Map<String, dynamic> attributes) {
    return _api.register(attributes);
  }

  @override
  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    final AuthenticatedSession session = await _api.login(
      email: email,
      password: password,
    );

    await _saveToken(session.token);
    return session.user;
  }

  @override
  Future<AuthUser> loginWithGoogle(String idToken) async {
    final AuthenticatedSession session = await _api.loginWithGoogle(idToken);
    await _saveToken(session.token);
    return session.user;
  }

  @override
  Future<AuthUser> linkGoogle(String idToken) async {
    final String token = await _requiredSavedToken();
    return _api.linkGoogle(idToken: idToken, bearerToken: token);
  }

  @override
  Future<AuthUser> completeOnboarding(Map<String, dynamic> attributes) async {
    final String token = await _requiredSavedToken();
    return _api.completeOnboarding(attributes: attributes, bearerToken: token);
  }

  @override
  Future<void> forgotPassword(String email) => _api.forgotPassword(email);

  @override
  Future<void> resetPassword({
    required String email,
    required String token,
    required String password,
    required String passwordConfirmation,
  }) {
    return _api.resetPassword(
      email: email,
      token: token,
      password: password,
      passwordConfirmation: passwordConfirmation,
    );
  }

  @override
  Future<AuthUser> restoreSession() async {
    final String? token = await _tokenStorage.read();

    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'No saved session was found.',
        isMissingSession: true,
      );
    }

    return _api.authenticatedUser(token);
  }

  @override
  Future<void> logout() async {
    final String? token = await _tokenStorage.read();

    if (token == null || token.isEmpty) {
      return;
    }

    try {
      await _api.logout(token);
    } finally {
      await _tokenStorage.delete();
    }
  }

  @override
  Future<AuthUser> refreshUser() async {
    final String? token = await _tokenStorage.read();

    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Your session has expired. Please sign in again.',
      );
    }

    return _api.authenticatedUser(token);
  }

  @override
  Future<void> resendVerificationNotification() async {
    final String token = await _requiredSavedToken();
    await _api.resendVerificationNotification(token);
  }

  @override
  Future<void> clearToken() => _tokenStorage.delete();

  Future<String> _requiredSavedToken() async {
    final String? token = await _tokenStorage.read();

    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Your session has expired. Please sign in again.',
      );
    }

    return token;
  }

  Future<void> _saveToken(String token) async {
    try {
      await _tokenStorage.write(token);
    } on Exception catch (error) {
      throw NetworkException(NetworkFailureType.secureStorage, cause: error);
    }
  }
}
