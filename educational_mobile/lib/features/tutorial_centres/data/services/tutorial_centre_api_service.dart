import '../../../../core/network/api_client.dart';
import '../models/paginated_result.dart';
import '../models/tutorial_centre.dart';
import '../models/tutorial_membership.dart';

class TutorialCentreApiService {
  const TutorialCentreApiService(this._client);

  final ApiClient _client;

  Future<PaginatedResult<TutorialCentre>> browse({
    required String bearerToken,
    int page = 1,
  }) async {
    final Map<String, dynamic> payload = await _client.get(
      '/api/v1/tutorials?page=$page',
      bearerToken: bearerToken,
    );
    final Map<String, dynamic> data = _data(payload);
    final List<TutorialCentre> centres = _items(data['tutorials'])
        .map(TutorialCentre.fromJson)
        .toList(growable: false);

    return PaginatedResult<TutorialCentre>.fromJson(
      _map(data['pagination']),
      centres,
    );
  }

  Future<TutorialCentre> details({
    required String bearerToken,
    required int tutorialId,
  }) async {
    final Map<String, dynamic> payload = await _client.get(
      '/api/v1/tutorials/$tutorialId',
      bearerToken: bearerToken,
    );
    return TutorialCentre.fromJson(_map(_data(payload)['tutorial']));
  }

  Future<TutorialCentre> create({
    required String bearerToken,
    required Map<String, dynamic> attributes,
  }) async {
    final Map<String, dynamic> payload = await _client.post(
      '/api/v1/tutorials',
      bearerToken: bearerToken,
      body: attributes,
    );
    return TutorialCentre.fromJson(_map(_data(payload)['tutorial']));
  }

  Future<TutorialCentre> update({
    required String bearerToken,
    required int tutorialId,
    required Map<String, dynamic> attributes,
  }) async {
    final Map<String, dynamic> payload = await _client.patch(
      '/api/v1/tutorials/$tutorialId',
      bearerToken: bearerToken,
      body: attributes,
    );
    return TutorialCentre.fromJson(_map(_data(payload)['tutorial']));
  }

  Future<void> delete({
    required String bearerToken,
    required int tutorialId,
  }) async {
    await _client.delete(
      '/api/v1/tutorials/$tutorialId',
      bearerToken: bearerToken,
    );
  }

  Future<TutorialMembership> join({
    required String bearerToken,
    required int tutorialId,
  }) async {
    final Map<String, dynamic> payload = await _client.post(
      '/api/v1/tutorials/$tutorialId/join',
      bearerToken: bearerToken,
    );
    return TutorialMembership.fromJson(_map(_data(payload)));
  }

  Future<PaginatedResult<TutorialMembership>> memberships({
    required String bearerToken,
    required int tutorialId,
    int page = 1,
  }) async {
    final Map<String, dynamic> payload = await _client.get(
      '/api/v1/tutorials/$tutorialId/memberships?page=$page',
      bearerToken: bearerToken,
    );
    final Map<String, dynamic> data = _data(payload);
    final List<TutorialMembership> memberships = _items(data['memberships'])
        .map(TutorialMembership.fromJson)
        .toList(growable: false);

    return PaginatedResult<TutorialMembership>.fromJson(
      _map(data['pagination']),
      memberships,
    );
  }

  Future<TutorialMembership> reviewMembership({
    required String bearerToken,
    required int tutorialId,
    required int membershipId,
    required String status,
  }) async {
    final Map<String, dynamic> payload = await _client.patch(
      '/api/v1/tutorials/$tutorialId/memberships/$membershipId',
      bearerToken: bearerToken,
      body: {'status': status},
    );
    return TutorialMembership.fromJson(_map(_data(payload)));
  }

  static Map<String, dynamic> _data(Map<String, dynamic> payload) {
    return _map(payload['data']);
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    throw const FormatException('The tutorial response is malformed.');
  }

  static List<Map<String, dynamic>> _items(Object? value) {
    if (value is! List) {
      throw const FormatException('The tutorial response is malformed.');
    }

    return value.whereType<Map<String, dynamic>>().toList(growable: false);
  }
}
