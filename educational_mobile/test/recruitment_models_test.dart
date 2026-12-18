import 'dart:convert';

import 'package:educational_mobile/core/network/api_client.dart';
import 'package:educational_mobile/features/recruitment/data/models/job_application.dart';
import 'package:educational_mobile/features/recruitment/data/models/job_vacancy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;

import 'package:educational_mobile/features/recruitment/data/services/recruitment_api_service.dart';

void main() {
  test('vacancy model parses backend profession, centre and job details', () {
    final JobVacancy vacancy = JobVacancy.fromJson({
      'id': 42,
      'title': 'Mathematics tutor',
      'description': 'Teach senior secondary mathematics.',
      'employment_type': 'part_time',
      'work_arrangement': 'hybrid',
      'status': 'published',
      'salary_min': 100000,
      'salary_max': 180000,
      'currency': 'NGN',
      'required_qualifications': ['B.Ed', 'Two years experience'],
      'profession': {'id': 2, 'name': 'Teacher'},
      'tutorial': {'id': 8, 'name': 'Northstar Tutorials'},
    });

    expect(vacancy.id, 42);
    expect(vacancy.profession, 'Teacher');
    expect(vacancy.tutorialName, 'Northstar Tutorials');
    expect(vacancy.qualifications, ['B.Ed', 'Two years experience']);
    expect(vacancy.salaryMin, 100000);
    expect(vacancy.workArrangement, 'hybrid');
  });

  test('application model parses applicant identity and interview details', () {
    final JobApplication application = JobApplication.fromJson({
      'id': 13,
      'status': 'interview_scheduled',
      'cover_letter': 'I have relevant experience.',
      'applicant': {'name': 'Ada Lovelace', 'email': 'ada@example.test'},
      'vacancy': {
        'title': 'Mathematics tutor',
        'tutorial': {'name': 'Northstar Tutorials'},
      },
      'interviews': [
        {'scheduled_at': '2026-12-20T10:00:00Z'},
      ],
    });

    expect(application.applicantName, 'Ada Lovelace');
    expect(application.applicantEmail, 'ada@example.test');
    expect(application.title, 'Mathematics tutor');
    expect(application.tutorialName, 'Northstar Tutorials');
    expect(application.interviewAt, DateTime.utc(2026, 12, 20, 10));
  });

  test('updating a vacancy uses the authenticated PATCH endpoint', () async {
    late http.Request request;
    final RecruitmentApiService service = RecruitmentApiService(
      ApiClient(
        baseUrl: 'https://api.example.test',
        client: MockClient((receivedRequest) async {
          request = receivedRequest;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'job': {
                  'id': 42,
                  'title': 'Mathematics tutor',
                  'description': 'Teach mathematics.',
                  'employment_type': 'part_time',
                  'status': 'paused',
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );

    final JobVacancy updated = await service.updateJob(
      bearerToken: 'sanctum-token',
      tutorialId: 8,
      jobId: 42,
      attributes: {'status': 'paused'},
    );

    expect(request.method, 'PATCH');
    expect(request.url.path, '/api/v1/tutorials/8/jobs/42');
    expect(request.headers['authorization'], 'Bearer sanctum-token');
    expect(jsonDecode(request.body), {'status': 'paused'});
    expect(updated.status, 'paused');
  });
}
