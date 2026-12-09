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
  });

  final String? dateOfBirth;
  final String? schoolName;
  final String? educationLevel;
  final String? bio;
  final String? qualification;
  final int? yearsExperience;
  final List<String> subjects;
  final bool? isVerified;

  factory AuthProfile.fromJson(Map<String, dynamic> json) {
    final Object? rawSubjects = json['subjects'];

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
    );
  }
}
