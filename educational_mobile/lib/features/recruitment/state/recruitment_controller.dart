import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../data/models/job_application.dart';
import '../data/models/job_vacancy.dart';
import '../data/repositories/recruitment_repository.dart';
import 'recruitment_state.dart';

class RecruitmentController extends ChangeNotifier {
  RecruitmentController(this._repository, {this.onSessionExpired});

  final RecruitmentRepository _repository;
  final Future<void> Function()? onSessionExpired;
  RecruitmentState _state = const RecruitmentState();
  RecruitmentState get state => _state;
  bool _isDisposed = false;
  int _centreJobsRequestId = 0;
  int _applicantsRequestId = 0;

  Future<void> loadJobs({String? search, bool loadMore = false}) async {
    if (_state.isLoadingJobs ||
        loadMore && _state.jobPage >= _state.jobLastPage ||
        !loadMore && _state.jobPage > 0) {
      return;
    }

    final int page = loadMore ? _state.jobPage + 1 : 1;
    _update(_state.copyWith(isLoadingJobs: true, clearError: true));
    try {
      final result = await _repository.browseJobs(page: page, search: search);
      _update(
        _state.copyWith(
          jobs: loadMore ? [..._state.jobs, ...result.items] : result.items,
          jobPage: result.currentPage,
          jobLastPage: result.lastPage,
          isLoadingJobs: false,
          clearError: true,
        ),
      );
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isLoadingJobs: false));
    }
  }

  Future<void> searchJobs(String search) async {
    _update(
      _state.copyWith(
        jobs: const [],
        jobPage: 0,
        jobLastPage: 1,
        clearError: true,
      ),
    );
    await loadJobs(search: search);
  }

  Future<void> loadApplications() async {
    if (_state.isLoadingApplications) {
      return;
    }
    _update(_state.copyWith(isLoadingApplications: true, clearError: true));
    try {
      final result = await _repository.myApplications();
      _update(
        _state.copyWith(
          applications: result.items,
          isLoadingApplications: false,
          clearError: true,
        ),
      );
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isLoadingApplications: false));
    }
  }

  Future<void> loadCentreJobs(int tutorialId) async {
    final int requestId = ++_centreJobsRequestId;
    _update(
      _state.copyWith(
        centreJobs: const [],
        applicants: const [],
        isLoadingCentreJobs: true,
        clearError: true,
      ),
    );
    try {
      final result = await _repository.centreJobs(tutorialId);
      if (requestId != _centreJobsRequestId) {
        return;
      }
      _update(
        _state.copyWith(
          centreJobs: result.items,
          isLoadingCentreJobs: false,
          clearError: true,
        ),
      );
    } on Object catch (error) {
      if (requestId != _centreJobsRequestId) {
        return;
      }
      await _handleFailure(error);
      _update(_state.copyWith(isLoadingCentreJobs: false));
    }
  }

  Future<void> loadApplicants(int tutorialId, int jobId) async {
    final int requestId = ++_applicantsRequestId;
    _update(
      _state.copyWith(
        applicants: const [],
        isLoadingApplicants: true,
        clearError: true,
      ),
    );
    try {
      final result = await _repository.applicants(tutorialId, jobId);
      if (requestId != _applicantsRequestId) {
        return;
      }
      _update(
        _state.copyWith(
          applicants: result.items,
          isLoadingApplicants: false,
          clearError: true,
        ),
      );
    } on Object catch (error) {
      if (requestId != _applicantsRequestId) {
        return;
      }
      await _handleFailure(error);
      _update(_state.copyWith(isLoadingApplicants: false));
    }
  }

  Future<JobApplication?> apply(
    int jobId, {
    String? coverLetter,
    String? cvFileName,
    Uint8List? cvBytes,
  }) async {
    if (_state.isSubmitting) {
      return null;
    }
    _update(_state.copyWith(isSubmitting: true, clearError: true));
    try {
      final application = await _repository.apply(
        jobId,
        coverLetter: coverLetter,
        cvFileName: cvFileName,
        cvBytes: cvBytes,
      );
      _update(
        _state.copyWith(
          applications: [application, ..._state.applications],
          isSubmitting: false,
          clearError: true,
        ),
      );
      return application;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return null;
    }
  }

  Future<bool> uploadProfessionCv(String fileName, Uint8List fileBytes) async {
    if (_state.isSubmitting) {
      return false;
    }
    _update(_state.copyWith(isSubmitting: true, clearError: true));
    try {
      await _repository.uploadProfessionCv(fileName, fileBytes);
      _update(_state.copyWith(isSubmitting: false, clearError: true));
      return true;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return false;
    }
  }

  Future<ApiDownloadedFile?> downloadProfessionCv() async {
    try {
      return await _repository.downloadProfessionCv();
    } on Object catch (error) {
      await _handleFailure(error);
      return null;
    }
  }

  Future<ApiDownloadedFile?> downloadApplicationCv(int applicationId) async {
    try {
      return await _repository.downloadApplicationCv(applicationId);
    } on Object catch (error) {
      await _handleFailure(error);
      return null;
    }
  }

  Future<JobVacancy?> createJob(
    int tutorialId,
    Map<String, dynamic> attributes,
  ) async {
    if (_state.isSubmitting) {
      return null;
    }
    _update(_state.copyWith(isSubmitting: true, clearError: true));
    try {
      final job = await _repository.createJob(tutorialId, attributes);
      _update(
        _state.copyWith(
          centreJobs: [job, ..._state.centreJobs],
          isSubmitting: false,
          clearError: true,
        ),
      );
      return job;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return null;
    }
  }

  Future<JobVacancy?> updateJob(
    int tutorialId,
    int jobId,
    Map<String, dynamic> attributes,
  ) async {
    if (_state.isSubmitting) {
      return null;
    }
    _update(_state.copyWith(isSubmitting: true, clearError: true));
    try {
      final JobVacancy job = await _repository.updateJob(
        tutorialId,
        jobId,
        attributes,
      );
      _update(
        _state.copyWith(
          centreJobs: _state.centreJobs
              .map((existing) => existing.id == job.id ? job : existing)
              .toList(growable: false),
          isSubmitting: false,
          clearError: true,
        ),
      );
      return job;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return null;
    }
  }

  Future<bool> deleteJob(int tutorialId, int jobId) async {
    if (_state.isSubmitting) {
      return false;
    }

    _update(_state.copyWith(isSubmitting: true, clearError: true));
    try {
      await _repository.deleteJob(tutorialId, jobId);
      _update(
        _state.copyWith(
          centreJobs: _state.centreJobs
              .where((job) => job.id != jobId)
              .toList(growable: false),
          applicants: const [],
          isSubmitting: false,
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

  Future<JobApplication?> actOnApplication(
    int tutorialId,
    int applicationId,
    Map<String, dynamic> attributes,
  ) async {
    if (_state.isSubmitting) {
      return null;
    }
    _update(_state.copyWith(isSubmitting: true, clearError: true));
    try {
      final application = await _repository.actOnApplication(
        tutorialId,
        applicationId,
        attributes,
      );
      _update(
        _state.copyWith(
          applicants: _state.applicants
              .map(
                (existing) =>
                    existing.id == application.id ? application : existing,
              )
              .toList(growable: false),
          isSubmitting: false,
          clearError: true,
        ),
      );
      return application;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return null;
    }
  }

  Future<JobApplication?> withdraw(int applicationId) async {
    if (_state.isSubmitting) {
      return null;
    }
    _update(_state.copyWith(isSubmitting: true, clearError: true));
    try {
      final application = await _repository.withdraw(applicationId);
      _update(
        _state.copyWith(
          applications: _state.applications
              .map(
                (existing) =>
                    existing.id == application.id ? application : existing,
              )
              .toList(growable: false),
          isSubmitting: false,
          clearError: true,
        ),
      );
      return application;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return null;
    }
  }

  Future<void> _handleFailure(Object error) async {
    if (error is ApiException && error.isUnauthorized) {
      await onSessionExpired?.call();
    }
    final String message = switch (error) {
      ApiException exception => exception.safeMessage,
      NetworkException exception => exception.message,
      FormatException() =>
        'The recruitment service returned an unexpected response.',
      _ => 'We could not complete that recruitment request. Please try again.',
    };
    _update(
      _state.copyWith(
        errorMessage: message,
        fieldErrors: error is ApiException ? error.fieldErrors : const {},
      ),
    );
  }

  void _update(RecruitmentState state) {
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
