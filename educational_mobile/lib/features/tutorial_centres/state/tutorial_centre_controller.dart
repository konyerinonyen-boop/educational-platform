import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../data/models/paginated_result.dart';
import '../data/models/tutorial_centre.dart';
import '../data/models/tutorial_membership.dart';
import '../data/repositories/tutorial_centre_repository.dart';
import 'tutorial_centre_state.dart';

class TutorialCentreController extends ChangeNotifier {
  TutorialCentreController(
    this._repository, {
    this.onSessionExpired,
    this.refreshAuthenticatedUser,
  });

  final TutorialCentreRepository _repository;
  final Future<void> Function()? onSessionExpired;
  final Future<void> Function()? refreshAuthenticatedUser;
  TutorialCentreState _state = const TutorialCentreState();
  TutorialCentreState get state => _state;
  bool _isDisposed = false;

  Future<void> loadCentres({bool loadMore = false}) async {
    if (_state.isLoadingCentres ||
        loadMore && !_state.hasMoreCentres ||
        !loadMore && _state.currentPage > 0) {
      return;
    }

    final int page = loadMore ? _state.currentPage + 1 : 1;
    _update(_state.copyWith(isLoadingCentres: true, clearError: true));

    try {
      final PaginatedResult<TutorialCentre> result = await _repository.browse(
        page: page,
      );
      _update(
        TutorialCentreState.fromCentrePage(_state, result, append: loadMore),
      );
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isLoadingCentres: false));
    }
  }

  Future<void> refreshCentres() async {
    _update(_state.copyWith(centres: const [], currentPage: 0, lastPage: 1));
    await loadCentres();
  }

  Future<TutorialCentre?> loadDetails(int tutorialId) async {
    if (_state.isLoadingDetails) {
      return null;
    }

    _update(
      _state.copyWith(
        isLoadingDetails: true,
        clearError: true,
        clearDetail: true,
      ),
    );

    try {
      final TutorialCentre centre = await _repository.details(tutorialId);
      _update(_state.copyWith(isLoadingDetails: false, detail: centre));
      return centre;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isLoadingDetails: false));
      return null;
    }
  }

  Future<TutorialCentre?> createCentre(Map<String, dynamic> attributes) async {
    if (_state.isSubmitting) {
      return null;
    }

    _beginSubmission();
    try {
      final TutorialCentre centre = await _repository.create(attributes);
      await refreshAuthenticatedUser?.call();
      _update(_state.copyWith(isSubmitting: false, clearError: true));
      return centre;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return null;
    }
  }

  Future<TutorialCentre?> updateCentre(
    int tutorialId,
    Map<String, dynamic> attributes,
  ) async {
    if (_state.isSubmitting) {
      return null;
    }

    _beginSubmission();
    try {
      final TutorialCentre centre = await _repository.update(
        tutorialId,
        attributes,
      );
      await refreshAuthenticatedUser?.call();
      _update(
        _state.copyWith(isSubmitting: false, detail: centre, clearError: true),
      );
      return centre;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return null;
    }
  }

  Future<bool> deleteCentre(int tutorialId) async {
    if (_state.isSubmitting) {
      return false;
    }

    _beginSubmission();
    try {
      await _repository.delete(tutorialId);
      await refreshAuthenticatedUser?.call();
      _update(
        _state.copyWith(
          isSubmitting: false,
          clearDetail: true,
          clearError: true,
        ),
      );
      return true;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return false;
    }
  }

  Future<TutorialMembership?> joinCentre(int tutorialId) async {
    if (_state.isSubmitting) {
      return null;
    }

    _beginSubmission();
    try {
      final TutorialMembership membership = await _repository.join(tutorialId);
      await refreshAuthenticatedUser?.call();
      _update(
        _state.copyWith(
          isSubmitting: false,
          lastMembership: membership,
          clearError: true,
        ),
      );
      return membership;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return null;
    }
  }

  Future<void> loadMemberships(int tutorialId, {bool loadMore = false}) async {
    if (_state.isLoadingMemberships || loadMore && !_state.hasMoreMemberships) {
      return;
    }

    final int page = loadMore ? _state.membershipPage + 1 : 1;
    _update(
      _state.copyWith(
        isLoadingMemberships: true,
        memberships: loadMore ? _state.memberships : const [],
        membershipPage: loadMore ? _state.membershipPage : 0,
        membershipLastPage: loadMore ? _state.membershipLastPage : 1,
        clearError: true,
      ),
    );

    try {
      final PaginatedResult<TutorialMembership> result = await _repository
          .memberships(tutorialId, page: page);
      final Map<int, TutorialMembership> merged = <int, TutorialMembership>{
        if (loadMore)
          for (final TutorialMembership membership in _state.memberships)
            membership.id: membership,
        for (final TutorialMembership membership in result.items)
          membership.id: membership,
      };
      _update(
        _state.copyWith(
          memberships: merged.values.toList(growable: false),
          membershipPage: result.currentPage,
          membershipLastPage: result.lastPage,
          isLoadingMemberships: false,
          clearError: true,
        ),
      );
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isLoadingMemberships: false));
    }
  }

  Future<TutorialMembership?> reviewMembership({
    required int tutorialId,
    required int membershipId,
    required String status,
  }) async {
    if (_state.isSubmitting) {
      return null;
    }

    _beginSubmission();
    try {
      final TutorialMembership membership = await _repository.reviewMembership(
        tutorialId: tutorialId,
        membershipId: membershipId,
        status: status,
      );
      await refreshAuthenticatedUser?.call();
      _update(
        _state.copyWith(
          isSubmitting: false,
          memberships: _state.memberships
              .map(
                (TutorialMembership existing) =>
                    existing.id == membership.id ? membership : existing,
              )
              .toList(growable: false),
          clearError: true,
        ),
      );
      return membership;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return null;
    }
  }

  void _beginSubmission() {
    _update(
      _state.copyWith(
        isSubmitting: true,
        clearError: true,
        clearLastMembership: true,
      ),
    );
  }

  Future<void> _handleFailure(Object error) async {
    if (error is ApiException && error.isUnauthorized) {
      await onSessionExpired?.call();
    }

    final String message = switch (error) {
      ApiException exception => exception.safeMessage,
      NetworkException exception => exception.message,
      FormatException() =>
        'The tutorial centre service returned an unexpected response.',
      _ =>
        'We could not complete that tutorial centre request. Please try again.',
    };

    _update(
      _state.copyWith(
        errorMessage: message,
        fieldErrors: error is ApiException ? error.fieldErrors : const {},
      ),
    );
  }

  void _update(TutorialCentreState state) {
    _state = state;
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
