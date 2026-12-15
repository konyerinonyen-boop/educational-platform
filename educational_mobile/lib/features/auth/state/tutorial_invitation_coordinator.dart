import '../data/models/tutorial_invitation.dart';
import '../data/repositories/tutorial_invitation_repository.dart';

/// Signature for refreshing the authenticated user after acceptance.
typedef RefreshUser = Future<void> Function();

/// Coordinates tutorial invitation preview and acceptance. Acceptance always
/// triggers a user refresh so membership state stays in one place.
class TutorialInvitationCoordinator {
  TutorialInvitationCoordinator(this._repository, this._refreshUser);

  final TutorialInvitationRepository _repository;
  final RefreshUser _refreshUser;

  Future<TutorialInvitation> preview(String token) {
    return _repository.preview(token);
  }

  /// Returns the membership that was joined, or null when it could not be
  /// accepted.
  Future<AcceptedTutorialMembership?> accept(String token) async {
    final AcceptedTutorialMembership membership = await _repository.accept(
      token,
    );
    await _refreshUser();
    return membership;
  }
}
