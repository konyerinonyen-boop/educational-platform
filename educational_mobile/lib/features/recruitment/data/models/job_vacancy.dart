class JobVacancy {
  const JobVacancy({
    required this.id,
    required this.title,
    required this.description,
    required this.employmentType,
    required this.status,
    this.profession,
    this.tutorialName,
    this.location,
    this.workArrangement = 'onsite',
    this.salaryMin,
    this.salaryMax,
    this.currency = 'NGN',
    this.applicationDeadline,
    this.applicationCount,
    this.qualifications = const [],
    this.responsibilities,
  });

  final int id;
  final String title;
  final String description;
  final String employmentType;
  final String status;
  final String? profession;
  final String? tutorialName;
  final String? location;
  final String workArrangement;
  final int? salaryMin;
  final int? salaryMax;
  final String currency;
  final DateTime? applicationDeadline;
  final int? applicationCount;
  final List<String> qualifications;
  final String? responsibilities;

  factory JobVacancy.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? profession =
        json['profession'] is Map<String, dynamic>
        ? json['profession'] as Map<String, dynamic>
        : null;
    final Map<String, dynamic>? tutorial =
        json['tutorial'] is Map<String, dynamic>
        ? json['tutorial'] as Map<String, dynamic>
        : null;
    final Object? rawQualifications = json['required_qualifications'];

    return JobVacancy(
      id: (json['id'] as num).toInt(),
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      employmentType: json['employment_type'] as String? ?? '',
      status: json['status'] as String? ?? '',
      profession: profession?['name'] as String?,
      tutorialName: tutorial?['name'] as String?,
      location: json['location'] as String?,
      workArrangement: json['work_arrangement'] as String? ?? 'onsite',
      salaryMin: (json['salary_min'] as num?)?.toInt(),
      salaryMax: (json['salary_max'] as num?)?.toInt(),
      currency: json['currency'] as String? ?? 'NGN',
      applicationDeadline: _parseDate(json['application_deadline']),
      applicationCount: (json['application_count'] as num?)?.toInt(),
      qualifications: rawQualifications is List
          ? rawQualifications.whereType<String>().toList(growable: false)
          : const [],
      responsibilities: json['responsibilities'] as String?,
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value is! String || value.isEmpty) {
      return null;
    }

    return DateTime.tryParse(value);
  }
}
