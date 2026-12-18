import 'package:educational_mobile/core/network/api_client.dart';

import '../models/auth_user.dart';
import '../models/authenticated_session.dart';

class AuthApiService {
  const AuthApiService(this._client);

  static const String _authPath = '/api/v1/auth';

  final ApiClient _client;

  Future<AuthUser> register(Map<String, dynamic> attributes) async {
    final response = await _client.post(
      '$_authPath/register',
      body: attributes,
    );

    return AuthUser.fromJson(_requiredMap(_requiredData(response)['user']));
  }

  Future<AuthenticatedSession> login({
    required String email,
    required String password,
  }) async {
    final response = await _client.post(
      '$_authPath/login',
      body: {'email': email, 'password': password},
    );

    final data = _requiredData(response);

    return AuthenticatedSession(
      user: AuthUser.fromJson(_requiredMap(data['user'])),
      token: _requiredToken(data['token']),
    );
  }

  Future<AuthenticatedSession> loginWithGoogle(String idToken) async {
    final response = await _client.post(
      '$_authPath/google',
      body: {'id_token': idToken},
    );

    final data = _requiredData(response);

    return AuthenticatedSession(
      user: AuthUser.fromJson(_requiredMap(data['user'])),
      token: _requiredToken(data['token']),
    );
  }

  Future<AuthUser> linkGoogle({
    required String idToken,
    required String bearerToken,
  }) async {
    final response = await _client.post(
      '$_authPath/google/link',
      body: {'id_token': idToken},
      bearerToken: bearerToken,
    );

    return AuthUser.fromJson(_requiredMap(_requiredData(response)['user']));
  }

  Future<AuthUser> completeOnboarding({
    required Map<String, dynamic> attributes,
    required String bearerToken,
  }) async {
    final response = await _client.post(
      '$_authPath/onboarding',
      body: attributes,
      bearerToken: bearerToken,
    );

    return AuthUser.fromJson(_requiredMap(_requiredData(response)['user']));
  }

  Future<void> forgotPassword(String email) async {
    await _client.post('$_authPath/forgot-password', body: {'email': email});
  }

  Future<String> verifyPasswordResetCode({
    required String email,
    required String code,
  }) async {
    final response = await _client.post(
      '$_authPath/password/verify-code',
      body: {'email': email, 'code': code},
    );

    final data = _requiredData(response);
    final token = data['reset_token'];

    if (token is! String || token.isEmpty) {
      throw const FormatException(
        'The OTP verification response did not include a reset token.',
      );
    }

    return token;
  }

  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _client.post(
      '$_authPath/reset-password',
      body: {
        'email': email,
        'reset_token': resetToken,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
  }

  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    await _client.post(
      '$_authPath/email/verify-code',
      body: {'email': email, 'code': code},
    );
  }

  Future<void> resendVerificationCode(String email) async {
    await _client.post('$_authPath/email/resend-code', body: {'email': email});
  }

  Future<void> logout(String token) async {
    await _client.post('$_authPath/logout', bearerToken: token);
  }

  Future<AuthUser> authenticatedUser(String token) async {
    final response = await _client.get('$_authPath/me', bearerToken: token);

    return AuthUser.fromJson(_requiredMap(_requiredData(response)['user']));
  }

  static Map<String, dynamic> _requiredData(Map<String, dynamic> response) {
    return _requiredMap(response['data']);
  }

  static String _requiredToken(Object? value) {
    if (value is String && value.isNotEmpty) return value;

    throw const FormatException('The login response did not include a token.');
  }

  static Map<String, dynamic> _requiredMap(Object? value) {
    if (value is Map<String, dynamic>) return value;

    throw const FormatException('The API response is missing expected data.');
  }
}
