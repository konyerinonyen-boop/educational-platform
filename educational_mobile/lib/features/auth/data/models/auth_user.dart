import 'auth_profile.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.roles,
    this.status = 'active',
    this.onboardingRequired = false,
    this.phone,
    this.emailVerifiedAt,
    this.phoneVerifiedAt,
    this.studentProfile,
    this.professionProfile,
    this.linkedProviders = const [],
    this.ownedTutorials = const [],
    this.tutorialMemberships = const [],
    this.tutorialEmployments = const [],
  });

  final int id;
  final String name;
  final String firstName;
  final String lastName;
  final String email;
  final List<String> roles;
  final String status;
  final bool onboardingRequired;
  final String? phone;
  final DateTime? emailVerifiedAt;
  final DateTime? phoneVerifiedAt;
  final AuthProfile? studentProfile;
  final AuthProfile? professionProfile;
  final List<String> linkedProviders;
  final List<OwnedTutorial> ownedTutorials;
  final List<AuthTutorialMembership> tutorialMemberships;
  final List<AuthTutorialEmployment> tutorialEmployments;

  bool get isEmailVerified => emailVerifiedAt != null;
  bool get isActive => status == 'active';

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final List<String> roles = (json['roles'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false);

    return AuthUser(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      email: json['email'] as String,
      roles: roles,
      status: json['status'] as String? ?? 'active',
      onboardingRequired: json['onboarding_required'] as bool? ?? roles.isEmpty,
      phone: json['phone'] as String?,
      emailVerifiedAt: _parseDate(json['email_verified_at']),
      phoneVerifiedAt: _parseDate(json['phone_verified_at']),
      studentProfile: _parseProfile(json['student_profile']),
      professionProfile: _parseProfile(
        json['profession_profile'] ?? json['teacher_profile'],
      ),
      linkedProviders: (json['linked_providers'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      ownedTutorials: _parseOwnedTutorials(json['owned_tutorials']),
      tutorialMemberships: _parseMemberships(json['tutorial_memberships']),
      tutorialEmployments: _parseEmployments(json['tutorial_employments']),
    );
  }

  static AuthProfile? _parseProfile(Object? value) {
    if (value is Map<String, dynamic>) {
      return AuthProfile.fromJson(value);
    }

    return null;
  }

  static List<OwnedTutorial> _parseOwnedTutorials(Object? value) {
    if (value is! List) {
      return const [];
    }

    return value
        .whereType<Map<String, dynamic>>()
        .map(OwnedTutorial.fromJson)
        .toList(growable: false);
  }

  static List<AuthTutorialMembership> _parseMemberships(Object? value) {
    if (value is! List) {
      return const [];
    }

    return value
        .whereType<Map<String, dynamic>>()
        .map(AuthTutorialMembership.fromJson)
        .toList(growable: false);
  }

  static List<AuthTutorialEmployment> _parseEmployments(Object? value) {
    if (value is! List) {
      return const [];
    }

    return value
        .whereType<Map<String, dynamic>>()
        .map(AuthTutorialEmployment.fromJson)
        .toList(growable: false);
  }

  static DateTime? _parseDate(Object? value) {
    if (value is! String || value.isEmpty) {
      return null;
    }

    return DateTime.tryParse(value);
  }
}

class OwnedTutorial {
  const OwnedTutorial({
    required this.id,
    required this.name,
    required this.slug,
    required this.status,
  });

  final int id;
  final String name;
  final String slug;
  final String status;

  factory OwnedTutorial.fromJson(Map<String, dynamic> json) {
    return OwnedTutorial(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      status: json['status'] as String? ?? '',
    );
  }
}

class AuthTutorialMembership {
  const AuthTutorialMembership({
    required this.tutorialId,
    required this.tutorialName,
    required this.role,
    required this.status,
    this.joinedAt,
  });

  final int tutorialId;
  final String? tutorialName;
  final String role;
  final String status;
  final DateTime? joinedAt;

  factory AuthTutorialMembership.fromJson(Map<String, dynamic> json) {
    return AuthTutorialMembership(
      tutorialId: (json['tutorial_id'] as num).toInt(),
      tutorialName: json['tutorial_name'] as String?,
      role: json['role'] as String? ?? '',
      status: json['status'] as String? ?? '',
      joinedAt: AuthUser._parseDate(json['joined_at']),
    );
  }
}

class AuthTutorialEmployment {
  const AuthTutorialEmployment({
    required this.tutorialId,
    required this.tutorialName,
    required this.role,
    required this.status,
  });

  final int tutorialId;
  final String tutorialName;
  final String role;
  final String status;

  factory AuthTutorialEmployment.fromJson(Map<String, dynamic> json) {
    return AuthTutorialEmployment(
      tutorialId: (json['tutorial_id'] as num).toInt(),
      tutorialName: json['tutorial_name'] as String? ?? 'Tutorial centre',
      role: json['role'] as String? ?? '',
      status: json['status'] as String? ?? '',
    );
  }
}
