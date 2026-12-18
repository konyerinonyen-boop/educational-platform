import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/core/storage/token_storage.dart';

import '../models/auth_user.dart';
import '../models/authenticated_session.dart';
import '../services/auth_api_service.dart';

abstract interface class AuthenticationRepository {
  Future<AuthUser> register(Map<String, dynamic> attributes);

  Future<AuthUser> login({
    required String email,
    required String password,
  });

  Future<AuthUser> loginWithGoogle(String idToken);

  Future<AuthUser> linkGoogle(String idToken);

  Future<AuthUser> completeOnboarding(
    Map<String, dynamic> attributes,
  );

  Future<void> forgotPassword(String email);

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
    required String passwordConfirmation,
  });

  Future<void> verifyEmailCode({
    required String email,
    required String code,
  });

  Future<void> resendVerificationCode(String email);

  Future<AuthUser> restoreSession();

  Future<void> logout();

  Future<AuthUser> refreshUser();

  Future<void> clearToken();
}

class ApiAuthenticationRepository
    implements AuthenticationRepository {
  const ApiAuthenticationRepository(
    this._api,
    this._tokenStorage,
  );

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
    final AuthenticatedSession session =
        await _api.loginWithGoogle(idToken);

    await _saveToken(session.token);
    return session.user;
  }

  @override
  Future<AuthUser> linkGoogle(String idToken) async {
    final String token = await _requiredSavedToken();

    return _api.linkGoogle(
      idToken: idToken,
      bearerToken: token,
    );
  }

  @override
  Future<AuthUser> completeOnboarding(
    Map<String, dynamic> attributes,
  ) async {
    final String token = await _requiredSavedToken();

    return _api.completeOnboarding(
      attributes: attributes,
      bearerToken: token,
    );
  }

  @override
  Future<void> forgotPassword(String email) {
    return _api.forgotPassword(email);
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) {
    return _api.resetPassword(
      email: email,
      code: code,
      password: password,
      passwordConfirmation: passwordConfirmation,
    );
  }

  @override
  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) {
    return _api.verifyEmailCode(
      email: email,
      code: code,
    );
  }

  @override
  Future<void> resendVerificationCode(String email) {
    return _api.resendVerificationCode(email);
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
  Future<void> clearToken() {
    return _tokenStorage.delete();
  }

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
      throw NetworkException(
        NetworkFailureType.secureStorage,
        cause: error,
      );
    }
  }
}