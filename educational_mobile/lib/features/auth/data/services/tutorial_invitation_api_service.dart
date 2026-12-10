import 'package:educational_mobile/core/network/api_client.dart';

import '../models/tutorial_invitation.dart';

class TutorialInvitationApiService {
  const TutorialInvitationApiService(this._client);

  static const String _basePath = '/api/v1/invitations';

  final ApiClient _client;

  Future<TutorialInvitation> preview(String token) async {
    final Map<String, dynamic> response = await _client.get(
      '$_basePath/${Uri.encodeComponent(token)}',
    );
    final Map<String, dynamic> data = _requiredMap(response['data']);

    return TutorialInvitation.fromJson(data);
  }

  Future<AcceptedTutorialMembership> accept({
    required String token,
    required String bearerToken,
  }) async {
    final Map<String, dynamic> response = await _client.post(
      '$_basePath/${Uri.encodeComponent(token)}/accept',
      bearerToken: bearerToken,
    );

    return AcceptedTutorialMembership.fromJson(_requiredMap(response['data']));
  }

  static Map<String, dynamic> _requiredMap(Object? value) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    throw const FormatException('The API response is missing expected data.');
  }
}
