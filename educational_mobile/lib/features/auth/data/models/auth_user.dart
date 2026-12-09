import 'auth_profile.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.roles,
    this.phone,
    this.emailVerifiedAt,
    this.phoneVerifiedAt,
    this.studentProfile,
    this.teacherProfile,
  });

  final int id;
  final String name;
  final String firstName;
  final String lastName;
  final String email;
  final List<String> roles;
  final String? phone;
  final DateTime? emailVerifiedAt;
  final DateTime? phoneVerifiedAt;
  final AuthProfile? studentProfile;
  final AuthProfile? teacherProfile;

  bool get isEmailVerified => emailVerifiedAt != null;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      email: json['email'] as String,
      roles: (json['roles'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      phone: json['phone'] as String?,
      emailVerifiedAt: _parseDate(json['email_verified_at']),
      phoneVerifiedAt: _parseDate(json['phone_verified_at']),
      studentProfile: _parseProfile(json['student_profile']),
      teacherProfile: _parseProfile(json['teacher_profile']),
    );
  }

  static AuthProfile? _parseProfile(Object? value) {
    if (value is Map<String, dynamic>) {
      return AuthProfile.fromJson(value);
    }

    return null;
  }

  static DateTime? _parseDate(Object? value) {
    if (value is! String || value.isEmpty) {
      return null;
    }

    return DateTime.tryParse(value);
  }
}
