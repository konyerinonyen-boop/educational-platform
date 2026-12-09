import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/core/storage/token_storage.dart';

import '../models/auth_user.dart';
import '../models/authenticated_session.dart';
import '../services/auth_api_service.dart';

abstract interface class AuthenticationRepository {
  Future<AuthUser> register(Map<String, dynamic> attributes);

  Future<AuthUser> login({required String email, required String password});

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

    try {
      await _tokenStorage.write(session.token);
    } on Exception catch (error) {
      throw NetworkException(
        'Could not securely save your session on this device.',
        cause: error,
      );
    }

    return session.user;
  }

  @override
  Future<AuthUser> restoreSession() async {
    final String? token = await _tokenStorage.read();

    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'No saved session was found.',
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
    final String? token = await _tokenStorage.read();

    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sign in before requesting a verification email.',
      );
    }

    await _api.resendVerificationNotification(token);
  }

  @override
  Future<void> clearToken() => _tokenStorage.delete();
}
