import 'package:educational_mobile/core/network/api_client.dart';

import '../models/auth_user.dart';
import '../models/authenticated_session.dart';

class AuthApiService {
  const AuthApiService(this._client);

  static const String _authPath = '/api/v1/auth';

  final ApiClient _client;

  Future<AuthUser> register(Map<String, dynamic> attributes) async {
    final Map<String, dynamic> response = await _client.post(
      '$_authPath/register',
      body: attributes,
    );

    return AuthUser.fromJson(_requiredMap(_requiredData(response)['user']));
  }

  Future<AuthenticatedSession> login({
    required String email,
    required String password,
  }) async {
    final Map<String, dynamic> response = await _client.post(
      '$_authPath/login',
      body: {'email': email, 'password': password},
    );
    final Map<String, dynamic> data = _requiredData(response);
    final Object? token = data['token'];

    if (token is! String || token.isEmpty) {
      throw const FormatException(
        'The login response did not include a token.',
      );
    }

    return AuthenticatedSession(
      user: AuthUser.fromJson(_requiredMap(data['user'])),
      token: token,
    );
  }

  Future<void> logout(String token) async {
    await _client.post('$_authPath/logout', bearerToken: token);
  }

  Future<AuthUser> authenticatedUser(String token) async {
    final Map<String, dynamic> response = await _client.get(
      '$_authPath/me',
      bearerToken: token,
    );

    return AuthUser.fromJson(_requiredMap(_requiredData(response)['user']));
  }

  Future<void> resendVerificationNotification(String token) async {
    await _client.post(
      '$_authPath/email/verification-notification',
      bearerToken: token,
    );
  }

  static Map<String, dynamic> _requiredData(Map<String, dynamic> response) {
    return _requiredMap(response['data']);
  }

  static Map<String, dynamic> _requiredMap(Object? value) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    throw const FormatException('The API response is missing expected data.');
  }
}
