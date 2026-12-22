import 'dart:convert';

import 'package:educational_mobile/core/network/api_client.dart';
import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/features/tutorial_centres/data/models/paginated_result.dart';
import 'package:educational_mobile/features/tutorial_centres/data/models/tutorial_centre.dart';
import 'package:educational_mobile/features/tutorial_centres/data/models/tutorial_membership.dart';
import 'package:educational_mobile/features/tutorial_centres/data/repositories/tutorial_centre_repository.dart';
import 'package:educational_mobile/features/tutorial_centres/data/services/tutorial_centre_api_service.dart';
import 'package:educational_mobile/features/tutorial_centres/state/tutorial_centre_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('TutorialCentreApiService', () {
    test('browses paginated centres with the saved bearer token', () async {
      late http.Request request;

      final TutorialCentreApiService service = _service((received) async {
        request = received;

        return _jsonResponse(
          _success({
            'tutorials': [
              {
                ..._centreJson(),
                'owner': {'id': 8, 'name': 'Centre Owner'},
                'members_count': 17,
              },
            ],
            'pagination': _pagination(currentPage: 2, lastPage: 3, total: 45),
          }),
        );
      });

      final PaginatedResult<TutorialCentre> result = await service.browse(
        bearerToken: 'sanctum-token',
        page: 2,
      );

      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/tutorials');
      expect(request.url.queryParameters['page'], '2');
      expect(request.headers['authorization'], 'Bearer sanctum-token');
      expect(result.items.single.owner?.name, 'Centre Owner');
      expect(result.items.single.membersCount, 17);
      expect(result.hasMore, isTrue);
    });

    test('loads centre details and sends create and update fields', () async {
      final List<http.Request> requests = [];

      final TutorialCentreApiService service = _service((request) async {
        requests.add(request);

        if (request.method == 'GET') {
          return _jsonResponse(_success({'tutorial': _centreJson()}));
        }

        return _jsonResponse(_success({'tutorial': _centreJson()}));
      });

      final Map<String, dynamic> fields = {
        'name': 'Updated Centre',
        'description': 'A focused learning centre.',
        'contact_email': 'owner@example.test',
        'contact_phone': '+2348000000000',
        'address': 'Lagos',
        'joining_policy': 'automatic',
      };

      await service.details(bearerToken: 'token', tutorialId: 31);

      await service.create(bearerToken: 'token', attributes: fields);

      await service.update(
        bearerToken: 'token',
        tutorialId: 31,
        attributes: fields,
      );

      expect(requests.map((request) => request.method), [
        'GET',
        'POST',
        'PATCH',
      ]);

      expect(requests[0].url.path, '/api/v1/tutorials/31');
      expect(requests[1].url.path, '/api/v1/tutorials');
      expect(jsonDecode(requests[1].body), fields);
      expect(requests[2].url.path, '/api/v1/tutorials/31');
      expect(jsonDecode(requests[2].body), fields);
    });

    test('deletes a tutorial centre using DELETE', () async {
      late http.Request request;

      final TutorialCentreApiService service = _service((received) async {
        request = received;

        return _jsonResponse(_success({'deleted': true}));
      });

      await service.delete(bearerToken: 'owner-token', tutorialId: 31);

      expect(request.method, 'DELETE');
      expect(request.url.path, '/api/v1/tutorials/31');
      expect(request.headers['authorization'], 'Bearer owner-token');
    });

    test(
      'joining respects server admission status for both policies',
      () async {
        final List<http.Request> requests = [];

        final List<Map<String, dynamic>> joinResponses = [
          {
            'membership_id': 70,
            'tutorial_id': 31,
            'role': 'student',
            'status': 'pending',
            'joined_at': null,
          },
          {
            'membership_id': 71,
            'tutorial_id': 32,
            'role': 'student',
            'status': 'active',
            'joined_at': '2026-12-14T12:00:00Z',
          },
        ];

        int responseIndex = 0;

        final TutorialCentreApiService service = _service((request) async {
          requests.add(request);

          return _jsonResponse(_success(joinResponses[responseIndex++]));
        });

        final TutorialMembership pending = await service.join(
          bearerToken: 'token',
          tutorialId: 31,
        );

        final TutorialMembership active = await service.join(
          bearerToken: 'token',
          tutorialId: 32,
        );

        expect(requests.map((request) => request.url.path), [
          '/api/v1/tutorials/31/join',
          '/api/v1/tutorials/32/join',
        ]);

        expect(pending.status, 'pending');
        expect(active.status, 'active');
        expect(active.joinedAt, isNotNull);
      },
    );

    test(
      'lists memberships and sends owner approve or reject decisions',
      () async {
        final List<http.Request> requests = [];
        int requestIndex = 0;

        final TutorialCentreApiService service = _service((request) async {
          requests.add(request);

          if (requestIndex++ == 0) {
            return _jsonResponse(
              _success({
                'memberships': [
                  {
                    'id': 100,
                    'tutorial_id': 31,
                    'user': {
                      'id': 18,
                      'name': 'Student Name',
                      'email': 'student@example.test',
                      'phone': '+2348111111111',
                    },
                    'role': 'student',
                    'status': 'pending',
                    'joined_at': null,
                  },
                ],
                'pagination': _pagination(),
              }),
            );
          }

          final Map<String, dynamic> sent =
              jsonDecode(request.body) as Map<String, dynamic>;

          return _jsonResponse(
            _success({
              'membership_id': 100,
              'tutorial_id': 31,
              'user_id': 18,
              'status': sent['status'],
              'joined_at': sent['status'] == 'active'
                  ? '2026-12-14T12:00:00Z'
                  : null,
            }),
          );
        });

        final PaginatedResult<TutorialMembership> page = await service
            .memberships(bearerToken: 'owner-token', tutorialId: 31);

        final TutorialMembership approved = await service.reviewMembership(
          bearerToken: 'owner-token',
          tutorialId: 31,
          membershipId: 100,
          status: 'active',
        );

        final TutorialMembership rejected = await service.reviewMembership(
          bearerToken: 'owner-token',
          tutorialId: 31,
          membershipId: 100,
          status: 'rejected',
        );

        expect(requests[0].url.path, '/api/v1/tutorials/31/memberships');

        expect(page.items.single.userName, 'Student Name');
        expect(requests[1].method, 'PATCH');
        expect(requests[1].url.path, '/api/v1/tutorials/31/memberships/100');

        expect(jsonDecode(requests[1].body), {'status': 'active'});
        expect(approved.status, 'active');
        expect(approved.userId, 18);
        expect(jsonDecode(requests[2].body), {'status': 'rejected'});
        expect(rejected.status, 'rejected');
      },
    );

    test('403 owner authorization errors remain safe API exceptions', () async {
      final TutorialCentreApiService service = _service((_) async {
        return _jsonResponse({
          'success': false,
          'message': 'You do not have permission to perform this action.',
        }, status: 403);
      });

      await expectLater(
        service.create(
          bearerToken: 'student-token',
          attributes: {'name': 'Not permitted'},
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.safeMessage,
            'safeMessage',
            'You do not have permission to perform this action.',
          ),
        ),
      );
    });
  });

  group('TutorialCentreController', () {
    test(
      'loads the empty state and preserves pagination loading state',
      () async {
        final TutorialCentreController controller = TutorialCentreController(
          _FakeTutorialCentreRepository(
            centrePages: [
              PaginatedResult<TutorialCentre>(
                items: const [],
                currentPage: 1,
                lastPage: 1,
                perPage: 20,
                total: 0,
              ),
            ],
          ),
        );

        await controller.loadCentres();

        expect(controller.state.centres, isEmpty);
        expect(controller.state.currentPage, 1);
        expect(controller.state.hasMoreCentres, isFalse);
        expect(controller.state.isLoadingCentres, isFalse);

        controller.dispose();
      },
    );

    test('surfaces safe service errors and finishes loading', () async {
      final TutorialCentreController controller = TutorialCentreController(
        _FakeTutorialCentreRepository(
          error: const ApiException(
            statusCode: 403,
            message: 'Internal access rule.',
          ),
        ),
      );

      await controller.loadCentres();

      expect(controller.state.errorMessage, contains('access'));
      expect(controller.state.isLoadingCentres, isFalse);

      controller.dispose();
    });

    test('preserves backend field validation errors', () async {
      final TutorialCentreController controller = TutorialCentreController(
        _FakeTutorialCentreRepository(
          error: const ApiException(
            statusCode: 422,
            message: 'Please review the form.',
            fieldErrors: {
              'name': ['A name is required.'],
            },
          ),
        ),
      );

      await controller.loadCentres();

      expect(controller.state.fieldErrors['name'], ['A name is required.']);

      expect(controller.state.isLoadingCentres, isFalse);

      controller.dispose();
    });

    test(
      'rejects unauthorized owner management through the API response',
      () async {
        final TutorialCentreController controller = TutorialCentreController(
          _FakeTutorialCentreRepository(
            error: const ApiException(statusCode: 404, message: 'Not found.'),
          ),
        );

        final TutorialCentre? created = await controller.createCentre({
          'name': 'Attempted centre',
        });

        expect(created, isNull);
        expect(controller.state.isSubmitting, isFalse);
        expect(controller.state.errorMessage, isNotNull);

        controller.dispose();
      },
    );

    test('deletes a centre and refreshes the owner data', () async {
      bool refreshed = false;

      final TutorialCentreController controller = TutorialCentreController(
        _FakeTutorialCentreRepository(),
        refreshAuthenticatedUser: () async {
          refreshed = true;
        },
      );

      final bool deleted = await controller.deleteCentre(31);

      expect(deleted, isTrue);
      expect(refreshed, isTrue);
      expect(controller.state.isSubmitting, isFalse);
      expect(controller.state.errorMessage, isNull);

      controller.dispose();
    });
  });
}

TutorialCentreApiService _service(
  Future<http.Response> Function(http.Request request) handler,
) {
  return TutorialCentreApiService(
    ApiClient(baseUrl: 'https://api.example.test', client: MockClient(handler)),
  );
}

http.Response _jsonResponse(Map<String, dynamic> body, {int status = 200}) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

Map<String, dynamic> _success(Map<String, dynamic> data) {
  return {'success': true, 'message': 'Success.', 'data': data};
}

Map<String, dynamic> _centreJson() {
  return {
    'id': 31,
    'name': 'Learning Centre',
    'slug': 'learning-centre-abc123',
    'description': 'A learning space.',
    'contact_email': 'centre@example.test',
    'contact_phone': '+2348000000000',
    'address': 'Lagos',
    'status': 'active',
    'joining_policy': 'approval',
  };
}

Map<String, dynamic> _pagination({
  int currentPage = 1,
  int lastPage = 1,
  int total = 1,
}) {
  return {
    'current_page': currentPage,
    'last_page': lastPage,
    'per_page': 20,
    'total': total,
  };
}

class _FakeTutorialCentreRepository implements TutorialCentreRepository {
  _FakeTutorialCentreRepository({this.centrePages, this.error});

  final List<PaginatedResult<TutorialCentre>>? centrePages;
  final Object? error;

  @override
  Future<PaginatedResult<TutorialCentre>> browse({int page = 1}) async {
    _throwError();

    return centrePages?[page - 1] ??
        PaginatedResult<TutorialCentre>(
          items: const [],
          currentPage: page,
          lastPage: page,
          perPage: 20,
          total: 0,
        );
  }

  @override
  Future<TutorialCentre> create(Map<String, dynamic> attributes) async {
    _throwError();
    return TutorialCentre.fromJson(_centreJson());
  }

  @override
  Future<TutorialCentre> details(int tutorialId) async {
    _throwError();
    return TutorialCentre.fromJson(_centreJson());
  }

  @override
  Future<void> delete(int tutorialId) async {
    _throwError();
  }

  @override
  Future<TutorialMembership> join(int tutorialId) async {
    _throwError();

    return const TutorialMembership(
      id: 8,
      tutorialId: 31,
      role: 'student',
      status: 'pending',
    );
  }

  @override
  Future<PaginatedResult<TutorialMembership>> memberships(
    int tutorialId, {
    int page = 1,
  }) async {
    _throwError();

    return const PaginatedResult<TutorialMembership>(
      items: [],
      currentPage: 1,
      lastPage: 1,
      perPage: 20,
      total: 0,
    );
  }

  @override
  Future<TutorialMembership> reviewMembership({
    required int tutorialId,
    required int membershipId,
    required String status,
  }) async {
    _throwError();

    return TutorialMembership(
      id: membershipId,
      tutorialId: tutorialId,
      role: 'student',
      status: status,
    );
  }

  @override
  Future<TutorialCentre> update(
    int tutorialId,
    Map<String, dynamic> attributes,
  ) async {
    _throwError();
    return TutorialCentre.fromJson(_centreJson());
  }

  void _throwError() {
    if (error != null) {
      throw error!;
    }
  }
}
