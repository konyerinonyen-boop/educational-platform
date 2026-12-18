import '../data/models/job_application.dart';
import '../data/models/job_vacancy.dart';

class RecruitmentState {
  const RecruitmentState({
    this.jobs = const [],
    this.applications = const [],
    this.centreJobs = const [],
    this.applicants = const [],
    this.jobPage = 0,
    this.jobLastPage = 1,
    this.isLoadingJobs = false,
    this.isLoadingApplications = false,
    this.isLoadingCentreJobs = false,
    this.isLoadingApplicants = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.fieldErrors = const {},
  });

  final List<JobVacancy> jobs;
  final List<JobApplication> applications;
  final List<JobVacancy> centreJobs;
  final List<JobApplication> applicants;
  final int jobPage;
  final int jobLastPage;
  final bool isLoadingJobs;
  final bool isLoadingApplications;
  final bool isLoadingCentreJobs;
  final bool isLoadingApplicants;
  final bool isSubmitting;
  final String? errorMessage;
  final Map<String, List<String>> fieldErrors;

  bool get hasMoreJobs => jobPage < jobLastPage;

  RecruitmentState copyWith({
    List<JobVacancy>? jobs,
    List<JobApplication>? applications,
    List<JobVacancy>? centreJobs,
    List<JobApplication>? applicants,
    int? jobPage,
    int? jobLastPage,
    bool? isLoadingJobs,
    bool? isLoadingApplications,
    bool? isLoadingCentreJobs,
    bool? isLoadingApplicants,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    Map<String, List<String>>? fieldErrors,
  }) {
    return RecruitmentState(
      jobs: jobs ?? this.jobs,
      applications: applications ?? this.applications,
      centreJobs: centreJobs ?? this.centreJobs,
      applicants: applicants ?? this.applicants,
      jobPage: jobPage ?? this.jobPage,
      jobLastPage: jobLastPage ?? this.jobLastPage,
      isLoadingJobs: isLoadingJobs ?? this.isLoadingJobs,
      isLoadingApplications:
          isLoadingApplications ?? this.isLoadingApplications,
      isLoadingCentreJobs: isLoadingCentreJobs ?? this.isLoadingCentreJobs,
      isLoadingApplicants: isLoadingApplicants ?? this.isLoadingApplicants,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      fieldErrors: fieldErrors ?? (clearError ? const {} : this.fieldErrors),
    );
  }
}
