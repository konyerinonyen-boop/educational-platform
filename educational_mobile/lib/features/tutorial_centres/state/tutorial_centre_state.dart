import '../data/models/paginated_result.dart';
import '../data/models/tutorial_centre.dart';
import '../data/models/tutorial_membership.dart';

class TutorialCentreState {
  const TutorialCentreState({
    this.centres = const [],
    this.memberships = const [],
    this.currentPage = 0,
    this.lastPage = 1,
    this.membershipPage = 0,
    this.membershipLastPage = 1,
    this.isLoadingCentres = false,
    this.isLoadingDetails = false,
    this.isLoadingMemberships = false,
    this.isSubmitting = false,
    this.detail,
    this.lastMembership,
    this.errorMessage,
    this.fieldErrors = const {},
  });

  final List<TutorialCentre> centres;
  final List<TutorialMembership> memberships;
  final int currentPage;
  final int lastPage;
  final int membershipPage;
  final int membershipLastPage;
  final bool isLoadingCentres;
  final bool isLoadingDetails;
  final bool isLoadingMemberships;
  final bool isSubmitting;
  final TutorialCentre? detail;
  final TutorialMembership? lastMembership;
  final String? errorMessage;
  final Map<String, List<String>> fieldErrors;

  bool get hasMoreCentres => currentPage < lastPage;
  bool get hasMoreMemberships => membershipPage < membershipLastPage;

  TutorialCentreState copyWith({
    List<TutorialCentre>? centres,
    List<TutorialMembership>? memberships,
    int? currentPage,
    int? lastPage,
    int? membershipPage,
    int? membershipLastPage,
    bool? isLoadingCentres,
    bool? isLoadingDetails,
    bool? isLoadingMemberships,
    bool? isSubmitting,
    TutorialCentre? detail,
    bool clearDetail = false,
    TutorialMembership? lastMembership,
    bool clearLastMembership = false,
    String? errorMessage,
    bool clearError = false,
    Map<String, List<String>>? fieldErrors,
  }) {
    return TutorialCentreState(
      centres: centres ?? this.centres,
      memberships: memberships ?? this.memberships,
      currentPage: currentPage ?? this.currentPage,
      lastPage: lastPage ?? this.lastPage,
      membershipPage: membershipPage ?? this.membershipPage,
      membershipLastPage: membershipLastPage ?? this.membershipLastPage,
      isLoadingCentres: isLoadingCentres ?? this.isLoadingCentres,
      isLoadingDetails: isLoadingDetails ?? this.isLoadingDetails,
      isLoadingMemberships: isLoadingMemberships ?? this.isLoadingMemberships,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      detail: clearDetail ? null : detail ?? this.detail,
      lastMembership: clearLastMembership
          ? null
          : lastMembership ?? this.lastMembership,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      fieldErrors: fieldErrors ?? (clearError ? const {} : this.fieldErrors),
    );
  }

  factory TutorialCentreState.fromCentrePage(
    TutorialCentreState current,
    PaginatedResult<TutorialCentre> page, {
    required bool append,
  }) {
    final Map<int, TutorialCentre> merged = <int, TutorialCentre>{
      if (append)
        for (final TutorialCentre centre in current.centres) centre.id: centre,
      for (final TutorialCentre centre in page.items) centre.id: centre,
    };

    return current.copyWith(
      centres: merged.values.toList(growable: false),
      currentPage: page.currentPage,
      lastPage: page.lastPage,
      isLoadingCentres: false,
      clearError: true,
    );
  }
}
