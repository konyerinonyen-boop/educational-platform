import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/core/storage/token_storage.dart';

import '../models/tutorial_invitation.dart';
import '../services/tutorial_invitation_api_service.dart';

abstract interface class TutorialInvitationRepository {
  Future<TutorialInvitation> preview(String token);

  Future<AcceptedTutorialMembership> accept(String token);
}

class ApiTutorialInvitationRepository implements TutorialInvitationRepository {
  const ApiTutorialInvitationRepository(this._api, this._tokenStorage);

  final TutorialInvitationApiService _api;
  final TokenStorage _tokenStorage;

  @override
  Future<TutorialInvitation> preview(String token) => _api.preview(token);

  @override
  Future<AcceptedTutorialMembership> accept(String token) async {
    final String? savedToken = await _tokenStorage.read();
    if (savedToken == null || savedToken.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sign in before accepting a tutorial invitation.',
      );
    }

    return _api.accept(token: token, bearerToken: savedToken);
  }
}
