import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/token_storage.dart';
import '../models/paginated_result.dart';
import '../models/tutorial_centre.dart';
import '../models/tutorial_membership.dart';
import '../services/tutorial_centre_api_service.dart';

abstract interface class TutorialCentreRepository {
  Future<PaginatedResult<TutorialCentre>> browse({int page = 1});

  Future<TutorialCentre> details(int tutorialId);

  Future<TutorialCentre> create(Map<String, dynamic> attributes);

  Future<TutorialCentre> update(
    int tutorialId,
    Map<String, dynamic> attributes,
  );
  Future<void> delete(int tutorialId);

  Future<TutorialMembership> join(int tutorialId);

  Future<PaginatedResult<TutorialMembership>> memberships(
    int tutorialId, {
    int page = 1,
  });

  Future<TutorialMembership> reviewMembership({
    required int tutorialId,
    required int membershipId,
    required String status,
  });
}

class ApiTutorialCentreRepository implements TutorialCentreRepository {
  const ApiTutorialCentreRepository(this._api, this._tokenStorage);

  final TutorialCentreApiService _api;
  final TokenStorage _tokenStorage;

  @override
  Future<PaginatedResult<TutorialCentre>> browse({int page = 1}) async {
    return _api.browse(bearerToken: await _requiredToken(), page: page);
  }

  @override
  Future<TutorialCentre> details(int tutorialId) async {
    return _api.details(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
    );
  }

  @override
  Future<TutorialCentre> create(Map<String, dynamic> attributes) async {
    return _api.create(
      bearerToken: await _requiredToken(),
      attributes: attributes,
    );
  }

  @override
  Future<TutorialCentre> update(
    int tutorialId,
    Map<String, dynamic> attributes,
  ) async {
    return _api.update(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      attributes: attributes,
    );
  }

  @override
  Future<void> delete(int tutorialId) async {
    await _api.delete(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
    );
  }

  @override
  Future<TutorialMembership> join(int tutorialId) async {
    return _api.join(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
    );
  }

  @override
  Future<PaginatedResult<TutorialMembership>> memberships(
    int tutorialId, {
    int page = 1,
  }) async {
    return _api.memberships(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      page: page,
    );
  }

  @override
  Future<TutorialMembership> reviewMembership({
    required int tutorialId,
    required int membershipId,
    required String status,
  }) async {
    return _api.reviewMembership(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      membershipId: membershipId,
      status: status,
    );
  }

  Future<String> _requiredToken() async {
    final String? token = await _tokenStorage.read();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Your session has expired. Please sign in again.',
      );
    }

    return token;
  }
}
