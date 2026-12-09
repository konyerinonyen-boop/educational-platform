import 'dart:async';
import 'dart:convert';

import 'package:educational_mobile/core/network/api_client.dart';
import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/core/storage/token_storage.dart';
import 'package:educational_mobile/features/auth/data/repositories/authentication_repository.dart';
import 'package:educational_mobile/features/auth/data/services/auth_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'registration posts the selected account type and returns user data',
    () async {
      late http.Request request;
      final AuthApiService service = AuthApiService(
        ApiClient(
          baseUrl: 'https://api.example.test',
          client: MockClient((receivedRequest) async {
            request = receivedRequest;
            return _jsonResponse(
              _successResponse(
                data: {
                  'user': _userJson(roles: ['teacher']),
                },
              ),
              201,
            );
          }),
        ),
      );

      final user = await service.register({
        'account_type': 'teacher',
        'first_name': 'Ada',
        'last_name': 'Lovelace',
        'email': 'ada@example.test',
        'password': 'secret-password',
        'password_confirmation': 'secret-password',
      });

      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/auth/register');
      expect(jsonDecode(request.body)['account_type'], 'teacher');
      expect(user.roles, ['teacher']);
      expect(user.emailVerifiedAt, isNull);
    },
  );

  test('login maps invalid credentials from the API response', () async {
    final AuthApiService service = AuthApiService(
      ApiClient(
        baseUrl: 'https://api.example.test',
        client: MockClient((_) async {
          return _jsonResponse({
            'success': false,
            'message': 'The provided credentials are incorrect.',
            'data': null,
          }, 401);
        }),
      ),
    );

    await expectLater(
      service.login(email: 'ada@example.test', password: 'bad-password'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 401)
            .having(
              (error) => error.message,
              'message',
              'Email or password is incorrect. Check your details and try again.',
            ),
      ),
    );
  });

  test('Laravel validation errors are mapped to field messages', () async {
    final AuthApiService service = AuthApiService(
      ApiClient(
        baseUrl: 'https://api.example.test',
        client: MockClient((_) async {
          return _jsonResponse({
            'message': 'The email has already been taken.',
            'errors': {
              'email': ['The email has already been taken.'],
              'phone': ['The phone has already been taken.'],
            },
          }, 422);
        }),
      ),
    );

    await expectLater(
      service.register({'email': 'duplicate@example.test'}),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 422)
            .having((error) => error.fieldErrors['email'], 'email errors', [
              'The email has already been taken.',
            ])
            .having((error) => error.fieldErrors['phone'], 'phone errors', [
              'The phone has already been taken.',
            ]),
      ),
    );
  });

  test('HTTP 500 responses never expose server exception details', () async {
    final AuthApiService service = AuthApiService(
      ApiClient(
        baseUrl: 'https://api.example.test',
        client: MockClient((_) async {
          return _jsonResponse({
            'message': 'SQLSTATE[HY000]: database failure at /var/www/app.php',
          }, 500);
        }),
      ),
    );

    await expectLater(
      service.login(email: 'ada@example.test', password: 'bad-password'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 500)
            .having(
              (error) => error.safeMessage,
              'safeMessage',
              'The service is temporarily unavailable. Please try again shortly.',
            )
            .having(
              (error) => error.toString(),
              'toString',
              'The service is temporarily unavailable. Please try again shortly.',
            ),
      ),
    );
  });

  test('HTTP 500 with malformed body still returns a safe API error', () async {
    final ApiClient client = ApiClient(
      baseUrl: 'https://api.example.test',
      client: MockClient((_) async {
        return http.Response(
          'Fatal error in /var/www/app.php',
          500,
          headers: {'content-type': 'text/html'},
        );
      }),
    );

    await expectLater(
      client.get('/api/v1/auth/me'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.safeMessage,
          'safeMessage',
          'The service is temporarily unavailable. Please try again shortly.',
        ),
      ),
    );
  });

  test(
    'HTTP 422 preserves field errors but does not show server message',
    () async {
      final AuthApiService service = AuthApiService(
        ApiClient(
          baseUrl: 'https://api.example.test',
          client: MockClient((_) async {
            return _jsonResponse({
              'message': 'SQLSTATE internal path /var/app.php',
              'errors': {
                'email': ['The email has already been taken.'],
                'phone': ['SQLSTATE database exception at /var/app.php'],
              },
            }, 422);
          }),
        ),
      );

      await expectLater(
        service.register({'email': 'duplicate@example.test'}),
        throwsA(
          isA<ApiException>()
              .having(
                (error) => error.safeMessage,
                'safeMessage',
                'Please check the highlighted fields and try again.',
              )
              .having((error) => error.fieldErrors['email'], 'email errors', [
                'The email has already been taken.',
              ])
              .having(
                (error) => error.fieldErrors.containsKey('phone'),
                'unsafe field omitted',
                isFalse,
              ),
        ),
      );
    },
  );

  test('network timeout returns readable retry guidance', () async {
    final ApiClient client = ApiClient(
      baseUrl: 'https://api.example.test',
      timeout: const Duration(milliseconds: 1),
      client: MockClient((_) => Completer<http.Response>().future),
    );

    await expectLater(
      client.get('/api/v1/auth/me'),
      throwsA(
        isA<NetworkException>()
            .having((error) => error.type, 'type', NetworkFailureType.timeout)
            .having(
              (error) => error.message,
              'message',
              'The request timed out. Check your connection and try again.',
            ),
      ),
    );
  });

  test('nested subject validation errors map to the subjects field', () async {
    final AuthApiService service = AuthApiService(
      ApiClient(
        baseUrl: 'https://api.example.test',
        client: MockClient((_) async {
          return _jsonResponse({
            'message': 'The subjects field is invalid.',
            'errors': {
              'subjects.0': ['The selected subject is invalid.'],
            },
          }, 422);
        }),
      ),
    );

    await expectLater(
      service.register({
        'subjects': ['Unknown subject'],
      }),
      throwsA(
        isA<ApiException>().having(
          (error) => error.fieldErrors['subjects'],
          'subjects errors',
          ['The selected subject is invalid.'],
        ),
      ),
    );
  });

  test('login persists the Sanctum token returned by the API', () async {
    final _MemoryTokenStorage storage = _MemoryTokenStorage();
    final AuthenticationRepository repository = _repository(
      storage: storage,
      handler: (_) async => _jsonResponse(_loginResponse(), 200),
    );

    final user = await repository.login(
      email: 'ada@example.test',
      password: 'secret-password',
    );

    expect(user.roles, ['student']);
    expect(storage.value, 'plain-sanctum-token');
  });

  test(
    'logout sends the bearer token and clears local token storage',
    () async {
      final _MemoryTokenStorage storage = _MemoryTokenStorage()
        ..value = 'plain-sanctum-token';
      late http.Request request;
      final AuthenticationRepository repository = _repository(
        storage: storage,
        handler: (receivedRequest) async {
          request = receivedRequest;
          return _jsonResponse(_successResponse(data: null), 200);
        },
      );

      await repository.logout();

      expect(request.url.path, '/api/v1/auth/logout');
      expect(request.headers['authorization'], 'Bearer plain-sanctum-token');
      expect(storage.value, isNull);
    },
  );

  test(
    'authenticated-user retrieval requests the profile with a bearer token',
    () async {
      final _MemoryTokenStorage storage = _MemoryTokenStorage()
        ..value = 'plain-sanctum-token';
      late http.Request request;
      final AuthenticationRepository repository = _repository(
        storage: storage,
        handler: (receivedRequest) async {
          request = receivedRequest;
          return _jsonResponse(
            _successResponse(
              data: {
                'user': _userJson(roles: ['tutorial_owner']),
              },
            ),
            200,
          );
        },
      );

      final user = await repository.restoreSession();

      expect(request.url.path, '/api/v1/auth/me');
      expect(request.headers['authorization'], 'Bearer plain-sanctum-token');
      expect(user.roles, ['tutorial_owner']);
    },
  );

  test(
    'resending verification uses the authenticated notification endpoint',
    () async {
      final _MemoryTokenStorage storage = _MemoryTokenStorage()
        ..value = 'plain-sanctum-token';
      late http.Request request;
      final AuthenticationRepository repository = _repository(
        storage: storage,
        handler: (receivedRequest) async {
          request = receivedRequest;
          return _jsonResponse(_successResponse(data: null), 202);
        },
      );

      await repository.resendVerificationNotification();

      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/auth/email/verification-notification');
      expect(request.headers['authorization'], 'Bearer plain-sanctum-token');
    },
  );
}

AuthenticationRepository _repository({
  required _MemoryTokenStorage storage,
  required Future<http.Response> Function(http.Request) handler,
}) {
  return ApiAuthenticationRepository(
    AuthApiService(
      ApiClient(
        baseUrl: 'https://api.example.test',
        client: MockClient(handler),
      ),
    ),
    storage,
  );
}

Map<String, dynamic> _loginResponse() {
  return _successResponse(
    data: {
      'user': _userJson(roles: ['student']),
      'token': 'plain-sanctum-token',
    },
  );
}

Map<String, dynamic> _successResponse({required Object? data}) {
  return {'success': true, 'message': 'ok', 'data': data};
}

Map<String, dynamic> _userJson({required List<String> roles}) {
  return {
    'id': 42,
    'name': 'Ada Lovelace',
    'first_name': 'Ada',
    'last_name': 'Lovelace',
    'email': 'ada@example.test',
    'phone': null,
    'email_verified_at': null,
    'phone_verified_at': null,
    'roles': roles,
    'student_profile': null,
    'teacher_profile': null,
  };
}

http.Response _jsonResponse(Map<String, dynamic> body, int statusCode) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: {'content-type': 'application/json'},
  );
}

class _MemoryTokenStorage implements TokenStorage {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async {
    value = token;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}
