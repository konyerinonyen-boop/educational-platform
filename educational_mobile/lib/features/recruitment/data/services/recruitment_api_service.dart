import 'dart:typed_data';

import '../../../../core/network/api_client.dart';
import '../../../tutorial_centres/data/models/paginated_result.dart';
import '../models/job_application.dart';
import '../models/job_vacancy.dart';

class RecruitmentApiService {
  const RecruitmentApiService(this._client);

  final ApiClient _client;

  Future<Map<String, dynamic>> updateProfessionProfileWithCv({
    required String bearerToken,
    required String fileName,
    required Uint8List fileBytes,
  }) {
    return _client.postMultipart(
      '/api/v1/me/profession-profile',
      bearerToken: bearerToken,
      fields: const {},
      fileField: 'cv',
      fileName: fileName,
      fileBytes: fileBytes,
      spoofPatch: true,
    );
  }

  Future<ApiDownloadedFile> professionCv({required String bearerToken}) {
    return _client.getFile(
      '/api/v1/me/profession-profile/cv',
      bearerToken: bearerToken,
      fallbackFileName: 'profession-cv',
    );
  }

  Future<PaginatedResult<JobVacancy>> browseJobs({
    required String bearerToken,
    int page = 1,
    String? search,
  }) async {
    final Map<String, String> query = {'page': '$page'};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    final Map<String, dynamic> data = _data(
      await _client.get(
        '/api/v1/jobs?${Uri(queryParameters: query).query}',
        bearerToken: bearerToken,
      ),
    );
    final List<JobVacancy> jobs = _items(data['jobs'])
        .map(JobVacancy.fromJson)
        .toList(growable: false);

    return PaginatedResult<JobVacancy>.fromJson(_map(data['pagination']), jobs);
  }

  Future<JobVacancy> createJob({
    required String bearerToken,
    required int tutorialId,
    required Map<String, dynamic> attributes,
  }) async {
    final Map<String, dynamic> data = _data(
      await _client.post(
        '/api/v1/tutorials/$tutorialId/jobs',
        bearerToken: bearerToken,
        body: attributes,
      ),
    );
    return JobVacancy.fromJson(_map(data['job']));
  }

  Future<JobVacancy> updateJob({
    required String bearerToken,
    required int tutorialId,
    required int jobId,
    required Map<String, dynamic> attributes,
  }) async {
    final Map<String, dynamic> data = _data(
      await _client.patch(
        '/api/v1/tutorials/$tutorialId/jobs/$jobId',
        bearerToken: bearerToken,
        body: attributes,
      ),
    );
    return JobVacancy.fromJson(_map(data['job']));
  }

  Future<void> deleteJob({
    required String bearerToken,
    required int tutorialId,
    required int jobId,
  }) async {
    await _client.delete(
      '/api/v1/tutorials/$tutorialId/jobs/$jobId',
      bearerToken: bearerToken,
    );
  }

  Future<PaginatedResult<JobVacancy>> centreJobs({
    required String bearerToken,
    required int tutorialId,
    int page = 1,
  }) async {
    final Map<String, dynamic> data = _data(
      await _client.get(
        '/api/v1/tutorials/$tutorialId/jobs?page=$page',
        bearerToken: bearerToken,
      ),
    );
    final List<JobVacancy> jobs = _items(data['jobs'])
        .map(JobVacancy.fromJson)
        .toList(growable: false);

    return PaginatedResult<JobVacancy>.fromJson(_map(data['pagination']), jobs);
  }

  Future<PaginatedResult<JobApplication>> myApplications({
    required String bearerToken,
    int page = 1,
  }) async {
    final Map<String, dynamic> data = _data(
      await _client.get(
        '/api/v1/me/job-applications?page=$page',
        bearerToken: bearerToken,
      ),
    );
    final List<JobApplication> applications = _items(data['applications'])
        .map(JobApplication.fromJson)
        .toList(growable: false);

    return PaginatedResult<JobApplication>.fromJson(
      _map(data['pagination']),
      applications,
    );
  }

  Future<JobApplication> apply({
    required String bearerToken,
    required int jobId,
    String? coverLetter,
    String? cvFileName,
    Uint8List? cvBytes,
  }) async {
    final Map<String, dynamic> response;
    if (cvFileName != null && cvBytes != null) {
      final Map<String, String> fields = {};
      if (coverLetter != null) {
        fields['cover_letter'] = coverLetter;
      }
      response = await _client.postMultipart(
        '/api/v1/jobs/$jobId/applications',
        bearerToken: bearerToken,
        fields: fields,
        fileField: 'cv',
        fileName: cvFileName,
        fileBytes: cvBytes,
      );
    } else {
      response = await _client.post(
        '/api/v1/jobs/$jobId/applications',
        bearerToken: bearerToken,
        body: {'cover_letter': coverLetter},
      );
    }
    final Map<String, dynamic> data = _data(response);
    return JobApplication.fromJson(_map(data['application']));
  }

  Future<ApiDownloadedFile> applicationCv({
    required String bearerToken,
    required int applicationId,
  }) {
    return _client.getFile(
      '/api/v1/job-applications/$applicationId/cv',
      bearerToken: bearerToken,
      fallbackFileName: 'application-$applicationId-cv',
    );
  }

  Future<JobApplication> withdraw({
    required String bearerToken,
    required int applicationId,
  }) async {
    final Map<String, dynamic> data = _data(
      await _client.delete(
        '/api/v1/me/job-applications/$applicationId',
        bearerToken: bearerToken,
      ),
    );
    return JobApplication.fromJson(_map(data['application']));
  }

  Future<PaginatedResult<JobApplication>> applicants({
    required String bearerToken,
    required int tutorialId,
    required int jobId,
    int page = 1,
  }) async {
    final Map<String, dynamic> data = _data(
      await _client.get(
        '/api/v1/tutorials/$tutorialId/jobs/$jobId/applications?page=$page',
        bearerToken: bearerToken,
      ),
    );
    final List<JobApplication> applications = _items(data['applications'])
        .map(JobApplication.fromJson)
        .toList(growable: false);

    return PaginatedResult<JobApplication>.fromJson(
      _map(data['pagination']),
      applications,
    );
  }

  Future<JobApplication> actOnApplication({
    required String bearerToken,
    required int tutorialId,
    required int applicationId,
    required Map<String, dynamic> attributes,
  }) async {
    final Map<String, dynamic> data = _data(
      await _client.patch(
        '/api/v1/tutorials/$tutorialId/job-applications/$applicationId',
        bearerToken: bearerToken,
        body: attributes,
      ),
    );
    return JobApplication.fromJson(_map(data['application']));
  }

  static Map<String, dynamic> _data(Map<String, dynamic> payload) =>
      _map(payload['data']);

  static Map<String, dynamic> _map(Object? value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    throw const FormatException('The recruitment response is malformed.');
  }

  static List<Map<String, dynamic>> _items(Object? value) {
    if (value is! List) {
      throw const FormatException('The recruitment response is malformed.');
    }
    return value.whereType<Map<String, dynamic>>().toList(growable: false);
  }
}
