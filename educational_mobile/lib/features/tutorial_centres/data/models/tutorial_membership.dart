class TutorialMembership {
  const TutorialMembership({
    required this.id,
    required this.tutorialId,
    required this.role,
    required this.status,
    this.userId,
    this.userName,
    this.email,
    this.phone,
    this.joinedAt,
  });

  final int id;
  final int tutorialId;
  final String role;
  final String status;
  final int? userId;
  final String? userName;
  final String? email;
  final String? phone;
  final DateTime? joinedAt;

  factory TutorialMembership.fromJson(Map<String, dynamic> json) {
    final Object? user = json['user'];
    final Map<String, dynamic>? userJson = user is Map<String, dynamic>
        ? user
        : null;

    return TutorialMembership(
      id: (json['id'] as num? ?? json['membership_id'] as num).toInt(),
      tutorialId: (json['tutorial_id'] as num).toInt(),
      role: json['role'] as String? ?? 'student',
      status: json['status'] as String? ?? '',
      userId: (userJson?['id'] as num? ?? json['user_id'] as num?)?.toInt(),
      userName: userJson?['name'] as String?,
      email: userJson?['email'] as String?,
      phone: userJson?['phone'] as String?,
      joinedAt: _parseDate(json['joined_at']),
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value is! String || value.isEmpty) {
      return null;
    }

    return DateTime.tryParse(value);
  }
}
