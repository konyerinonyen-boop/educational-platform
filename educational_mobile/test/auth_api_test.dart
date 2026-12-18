import 'dart:async';
import 'dart:convert';

import 'package:educational_mobile/core/network/api_client.dart';
import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/core/storage/token_storage.dart';
import 'package:educational_mobile/features/auth/data/models/auth_user.dart';
import 'package:educational_mobile/features/auth/data/repositories/authentication_repository.dart';
import 'package:educational_mobile/features/auth/data/services/auth_api_service.dart';
import 'package:educational_mobile/features/auth/data/services/tutorial_invitation_api_service.dart';
import 'package:educational_mobile/features/auth/data/repositories/tutorial_invitation_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('authenticated user parses capabilities and tutorial memberships', () {
    final AuthUser user = AuthUser.fromJson({
      ..._userJson(roles: ['student', 'profession']),
      'status': 'active',
      'onboarding_required': false,
      'linked_providers': ['google'],
      'owned_tutorials': [
        {
          'id': 5,
          'name': 'JAMB Tutorials',
          'slug': 'jamb-tutorials',
          'status': 'active',
        },
      ],
      'tutorial_memberships': [
        {
          'tutorial_id': 6,
          'tutorial_name': 'Physics Club',
          'role': 'teacher',
          'status': 'active',
          'joined_at': '2026-12-08T10:00:00Z',
        },
      ],
      'tutorial_employments': [
        {
          'tutorial_id': 9,
          'tutorial_name': 'Northstar Tutorials',
          'role': 'Mathematics teacher',
          'status': 'active',
        },
      ],
    });

    expect(user.roles, ['student', 'profession']);
    expect(user.onboardingRequired, isFalse);
    expect(user.linkedProviders, ['google']);
    expect(user.ownedTutorials.single.name, 'JAMB Tutorials');
    expect(user.tutorialMemberships.single.tutorialName, 'Physics Club');
    expect(user.tutorialEmployments.single.tutorialName, 'Northstar Tutorials');
    expect(user.tutorialEmployments.single.role, 'Mathematics teacher');
  });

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
                  'user': _userJson(roles: ['profession']),
                },
              ),
              201,
            );
          }),
        ),
      );

      final user = await service.register({
        'account_type': 'profession',
        'first_name': 'Ada',
        'last_name': 'Lovelace',
        'email': 'ada@example.test',
        'password': 'secret-password',
        'password_confirmation': 'secret-password',
      });

      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/auth/register');
      expect(jsonDecode(request.body)['account_type'], 'profession');
      expect(user.roles, ['profession']);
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
              'Your sign-in details are incorrect or your session has expired. Please sign in again.',
            ),
      ),
    );
  });

  test(
    'Google login sends only the verified ID token and persists API token',
    () async {
      final _MemoryTokenStorage storage = _MemoryTokenStorage();
      late http.Request request;
      final AuthenticationRepository repository = _repository(
        storage: storage,
        handler: (receivedRequest) async {
          request = receivedRequest;
          return _jsonResponse(_loginResponse(), 200);
        },
      );

      await repository.loginWithGoogle('signed-google-id-token');

      expect(request.url.path, '/api/v1/auth/google');
      expect(jsonDecode(request.body), {'id_token': 'signed-google-id-token'});
      expect(storage.value, 'plain-sanctum-token');
    },
  );

  test(
    'Google linking sends the Sanctum token and selected Google ID token',
    () async {
      final _MemoryTokenStorage storage = _MemoryTokenStorage()
        ..value = 'plain-sanctum-token';
      late http.Request request;
      final AuthenticationRepository repository = _repository(
        storage: storage,
        handler: (receivedRequest) async {
          request = receivedRequest;
          return _successResponse(
            data: {
              'user': _userJson(roles: ['student']),
            },
          ).toResponse();
        },
      );

      await repository.linkGoogle('signed-google-id-token');

      expect(request.url.path, '/api/v1/auth/google/link');
      expect(request.headers['authorization'], 'Bearer plain-sanctum-token');
      expect(jsonDecode(request.body), {'id_token': 'signed-google-id-token'});
    },
  );

  test(
    'onboarding uses the authenticated endpoint and preserves capabilities',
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
                'user': _userJson(roles: ['student', 'profession']),
              },
            ),
            200,
          );
        },
      );

      final user = await repository.completeOnboarding({
        'account_type': 'profession',
        'subjects': ['Mathematics'],
      });

      expect(request.url.path, '/api/v1/auth/onboarding');
      expect(request.headers['authorization'], 'Bearer plain-sanctum-token');
      expect(user.roles, ['student', 'profession']);
    },
  );

  test('password recovery uses OTP verification and a reset grant', () async {
    final List<http.Request> requests = [];
    var requestCount = 0;

    final AuthenticationRepository repository = _repository(
      storage: _MemoryTokenStorage(),
      handler: (request) async {
        requests.add(request);
        requestCount++;

        if (requestCount == 2) {
          return _jsonResponse(
            _successResponse(data: {'reset_token': 'one-time-reset-grant'}),
            200,
          );
        }

        return _jsonResponse(
          _successResponse(data: null),
          requestCount == 1 ? 202 : 200,
        );
      },
    );

    await repository.forgotPassword('ada@example.test');

    final resetToken = await repository.verifyPasswordResetCode(
      email: 'ada@example.test',
      code: '123456',
    );

    await repository.resetPassword(
      email: 'ada@example.test',
      resetToken: resetToken,
      password: 'a-new-secret',
      passwordConfirmation: 'a-new-secret',
    );

    expect(requests[0].url.path, '/api/v1/auth/forgot-password');

    expect(jsonDecode(requests[0].body), {'email': 'ada@example.test'});

    expect(requests[1].url.path, '/api/v1/auth/password/verify-code');

    expect(jsonDecode(requests[1].body), {
      'email': 'ada@example.test',
      'code': '123456',
    });

    expect(requests[2].url.path, '/api/v1/auth/reset-password');

    expect(jsonDecode(requests[2].body), {
      'email': 'ada@example.test',
      'reset_token': 'one-time-reset-grant',
      'password': 'a-new-secret',
      'password_confirmation': 'a-new-secret',
    });
  });

  test('invitation preview and acceptance use the backend routes', () async {
    final _MemoryTokenStorage storage = _MemoryTokenStorage()
      ..value = 'plain-sanctum-token';
    final List<http.Request> requests = [];
    final ApiClient client = ApiClient(
      baseUrl: 'https://api.example.test',
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return _jsonResponse(
            _successResponse(
              data: {
                'tutorial': {'id': 5, 'name': 'JAMB Tutorials'},
                'role': 'teacher',
                'expires_at': null,
              },
            ),
            200,
          );
        }

        return _jsonResponse(
          _successResponse(
            data: {
              'tutorial_id': 5,
              'tutorial_name': 'JAMB Tutorials',
              'role': 'teacher',
              'status': 'active',
            },
          ),
          200,
        );
      }),
    );
    final TutorialInvitationRepository invitations =
        ApiTutorialInvitationRepository(
          TutorialInvitationApiService(client),
          storage,
        );

    final preview = await invitations.preview('invite-token');
    final accepted = await invitations.accept('invite-token');

    expect(preview.tutorialName, 'JAMB Tutorials');
    expect(preview.role, 'teacher');
    expect(requests[0].url.path, '/api/v1/invitations/invite-token');
    expect(requests[1].url.path, '/api/v1/invitations/invite-token/accept');
    expect(requests[1].headers['authorization'], 'Bearer plain-sanctum-token');
    expect(accepted.tutorialId, 5);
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
              'Our service is temporarily unavailable. Your information is safe. Please try again shortly.',
            )
            .having(
              (error) => error.toString(),
              'toString',
              'Our service is temporarily unavailable. Your information is safe. Please try again shortly.',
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
          'Our service is temporarily unavailable. Your information is safe. Please try again shortly.',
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
                'Some of the information you entered needs attention. Please review the highlighted fields.',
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
              'The request is taking longer than expected. Please try again.',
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

  test('resending verification posts the account email to the public code endpoint', () async {
    late http.Request request;
    final AuthenticationRepository repository = _repository(
      storage: _MemoryTokenStorage(),
      handler: (receivedRequest) async {
        request = receivedRequest;
        return _jsonResponse(_successResponse(data: null), 202);
      },
    );

    await repository.resendVerificationCode('ada@example.test');

    expect(request.method, 'POST');
    expect(request.url.path, '/api/v1/auth/email/resend-code');
    expect(jsonDecode(request.body), {'email': 'ada@example.test'});
  });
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

extension on Map<String, dynamic> {
  http.Response toResponse([int statusCode = 200]) {
    return _jsonResponse(this, statusCode);
  }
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
