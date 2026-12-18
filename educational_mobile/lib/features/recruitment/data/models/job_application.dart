class JobApplication {
  const JobApplication({
    required this.id,
    required this.status,
    required this.title,
    this.tutorialName,
    this.coverLetter,
    this.cvDownloadUrl,
    this.reviewNotes,
    this.offerSalary,
    this.interviewAt,
    this.applicantName,
    this.applicantEmail,
  });

  final int id;
  final String status;
  final String title;
  final String? tutorialName;
  final String? coverLetter;
  final String? cvDownloadUrl;
  final String? reviewNotes;
  final int? offerSalary;
  final DateTime? interviewAt;
  final String? applicantName;
  final String? applicantEmail;

  factory JobApplication.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? applicant =
        json['applicant'] is Map<String, dynamic>
        ? json['applicant'] as Map<String, dynamic>
        : null;
    final Map<String, dynamic>? vacancy =
        json['vacancy'] is Map<String, dynamic>
        ? json['vacancy'] as Map<String, dynamic>
        : null;
    final Map<String, dynamic>? tutorial =
        vacancy?['tutorial'] is Map<String, dynamic>
        ? vacancy!['tutorial'] as Map<String, dynamic>
        : null;
    final Object? interviews = json['interviews'];
    DateTime? interviewAt;
    if (interviews is List && interviews.isNotEmpty) {
      final Object? scheduledAt =
          (interviews.first as Map<String, dynamic>)['scheduled_at'];
      if (scheduledAt is String) {
        interviewAt = DateTime.tryParse(scheduledAt);
      }
    }

    return JobApplication(
      id: (json['id'] as num).toInt(),
      status: json['status'] as String? ?? '',
      title: vacancy?['title'] as String? ?? 'Vacancy',
      tutorialName: tutorial?['name'] as String?,
      coverLetter: json['cover_letter'] as String?,
      cvDownloadUrl: json['cv_download_url'] as String?,
      reviewNotes: json['review_notes'] as String?,
      offerSalary: (json['offer_salary'] as num?)?.toInt(),
      interviewAt: interviewAt,
      applicantName: applicant?['name'] as String?,
      applicantEmail: applicant?['email'] as String?,
    );
  }
}
