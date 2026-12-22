import 'dart:typed_data';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../tutorial_centres/data/models/paginated_result.dart';
import '../models/job_application.dart';
import '../models/job_vacancy.dart';
import '../services/recruitment_api_service.dart';

abstract interface class RecruitmentRepository {
  Future<PaginatedResult<JobVacancy>> browseJobs({
    int page = 1,
    String? search,
  });

  Future<JobApplication> apply(
    int jobId, {
    String? coverLetter,
    String? cvFileName,
    Uint8List? cvBytes,
  });

  Future<void> uploadProfessionCv(String fileName, Uint8List fileBytes);

  Future<ApiDownloadedFile> downloadProfessionCv();

  Future<ApiDownloadedFile> downloadApplicationCv(int applicationId);

  Future<PaginatedResult<JobApplication>> myApplications({int page = 1});

  Future<PaginatedResult<JobVacancy>> centreJobs(
    int tutorialId, {
    int page = 1,
  });

  Future<JobVacancy> createJob(int tutorialId, Map<String, dynamic> attributes);

  Future<JobVacancy> updateJob(
    int tutorialId,
    int jobId,
    Map<String, dynamic> attributes,
  );
  Future<void> deleteJob(int tutorialId, int jobId);

  Future<PaginatedResult<JobApplication>> applicants(
    int tutorialId,
    int jobId, {
    int page = 1,
  });

  Future<JobApplication> actOnApplication(
    int tutorialId,
    int applicationId,
    Map<String, dynamic> attributes,
  );

  Future<JobApplication> withdraw(int applicationId);
}

class ApiRecruitmentRepository implements RecruitmentRepository {
  const ApiRecruitmentRepository(this._api, this._tokenStorage);

  final RecruitmentApiService _api;
  final TokenStorage _tokenStorage;

  @override
  Future<PaginatedResult<JobVacancy>> browseJobs({
    int page = 1,
    String? search,
  }) async {
    return _api.browseJobs(
      bearerToken: await _requiredToken(),
      page: page,
      search: search,
    );
  }

  @override
  Future<JobApplication> apply(
    int jobId, {
    String? coverLetter,
    String? cvFileName,
    Uint8List? cvBytes,
  }) async {
    return _api.apply(
      bearerToken: await _requiredToken(),
      jobId: jobId,
      coverLetter: coverLetter,
      cvFileName: cvFileName,
      cvBytes: cvBytes,
    );
  }

  @override
  Future<void> uploadProfessionCv(String fileName, Uint8List fileBytes) async {
    await _api.updateProfessionProfileWithCv(
      bearerToken: await _requiredToken(),
      fileName: fileName,
      fileBytes: fileBytes,
    );
  }

  @override
  Future<ApiDownloadedFile> downloadProfessionCv() async {
    return _api.professionCv(bearerToken: await _requiredToken());
  }

  @override
  Future<ApiDownloadedFile> downloadApplicationCv(int applicationId) async {
    return _api.applicationCv(
      bearerToken: await _requiredToken(),
      applicationId: applicationId,
    );
  }

  @override
  Future<PaginatedResult<JobApplication>> myApplications({int page = 1}) async {
    return _api.myApplications(bearerToken: await _requiredToken(), page: page);
  }

  @override
  Future<PaginatedResult<JobVacancy>> centreJobs(
    int tutorialId, {
    int page = 1,
  }) async {
    return _api.centreJobs(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      page: page,
    );
  }

  @override
  Future<JobVacancy> createJob(
    int tutorialId,
    Map<String, dynamic> attributes,
  ) async {
    return _api.createJob(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      attributes: attributes,
    );
  }

  @override
  Future<JobVacancy> updateJob(
    int tutorialId,
    int jobId,
    Map<String, dynamic> attributes,
  ) async {
    return _api.updateJob(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      jobId: jobId,
      attributes: attributes,
    );
  }

  @override
  Future<void> deleteJob(int tutorialId, int jobId) async {
    await _api.deleteJob(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      jobId: jobId,
    );
  }

  @override
  Future<PaginatedResult<JobApplication>> applicants(
    int tutorialId,
    int jobId, {
    int page = 1,
  }) async {
    return _api.applicants(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      jobId: jobId,
      page: page,
    );
  }

  @override
  Future<JobApplication> actOnApplication(
    int tutorialId,
    int applicationId,
    Map<String, dynamic> attributes,
  ) async {
    return _api.actOnApplication(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      applicationId: applicationId,
      attributes: attributes,
    );
  }

  @override
  Future<JobApplication> withdraw(int applicationId) async {
    return _api.withdraw(
      bearerToken: await _requiredToken(),
      applicationId: applicationId,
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
