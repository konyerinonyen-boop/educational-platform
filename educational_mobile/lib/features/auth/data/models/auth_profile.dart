class AuthProfile {
  const AuthProfile({
    this.dateOfBirth,
    this.schoolName,
    this.educationLevel,
    this.bio,
    this.qualification,
    this.yearsExperience,
    this.subjects = const [],
    this.isVerified,
    this.headline,
    this.primaryProfession,
    this.profilePhotoUrl,
    this.skills = const [],
    this.employmentType,
    this.preferredLocation,
    this.availability,
    this.isJobSeeking,
    this.hasCv = false,
    this.qualifications = const [],
    this.workExperiences = const [],
  });

  final String? dateOfBirth;
  final String? schoolName;
  final String? educationLevel;
  final String? bio;
  final String? qualification;
  final int? yearsExperience;
  final List<String> subjects;
  final bool? isVerified;
  final String? headline;
  final String? primaryProfession;
  final String? profilePhotoUrl;
  final List<String> skills;
  final String? employmentType;
  final String? preferredLocation;
  final String? availability;
  final bool? isJobSeeking;
  final bool hasCv;
  final List<String> qualifications;
  final List<String> workExperiences;

  factory AuthProfile.fromJson(Map<String, dynamic> json) {
    final Object? rawSubjects = json['subjects'];
    final Object? rawSkills = json['skills'];
    final Object? rawPrimaryProfession = json['primary_profession'];
    final Object? rawQualifications = json['qualifications'];
    final Object? rawExperiences = json['work_experiences'];
    final Map<String, dynamic>? primaryProfession =
        rawPrimaryProfession is Map<String, dynamic>
        ? rawPrimaryProfession
        : null;

    return AuthProfile(
      dateOfBirth: json['date_of_birth'] as String?,
      schoolName: json['school_name'] as String?,
      educationLevel: json['education_level'] as String?,
      bio: json['bio'] as String?,
      qualification: json['qualification'] as String?,
      yearsExperience: (json['years_experience'] as num?)?.toInt(),
      subjects: rawSubjects is List
          ? rawSubjects.whereType<String>().toList(growable: false)
          : const [],
      isVerified: json['is_verified'] as bool?,
      headline: json['headline'] as String?,
      primaryProfession: primaryProfession?['name'] as String?,
      profilePhotoUrl: json['profile_photo_url'] as String?,
      skills: _stringList(rawSkills ?? rawSubjects),
      employmentType: json['employment_type'] as String?,
      preferredLocation: json['preferred_location'] as String?,
      availability: json['availability'] as String?,
      isJobSeeking: json['is_job_seeking'] as bool?,
      hasCv: json['has_cv'] as bool? ?? false,
      qualifications: _textItems(rawQualifications, 'qualification'),
      workExperiences: _textItems(rawExperiences, 'job_title'),
    );
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) {
      return const [];
    }

    return value.whereType<String>().toList(growable: false);
  }

  static List<String> _textItems(Object? value, String key) {
    if (value is! List) {
      return const [];
    }

    return value
        .whereType<Map<String, dynamic>>()
        .map((item) => item[key])
        .whereType<String>()
        .toList(growable: false);
  }
}
