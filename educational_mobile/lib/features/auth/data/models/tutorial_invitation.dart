class TutorialInvitation {
  const TutorialInvitation({
    required this.tutorialId,
    required this.tutorialName,
    required this.role,
    this.expiresAt,
  });

  final int tutorialId;
  final String tutorialName;
  final String role;
  final DateTime? expiresAt;

  factory TutorialInvitation.fromJson(Map<String, dynamic> json) {
    final Object? tutorialValue = json['tutorial'];
    final Map<String, dynamic> tutorial = tutorialValue is Map<String, dynamic>
        ? tutorialValue
        : const {};

    return TutorialInvitation(
      tutorialId: (tutorial['id'] as num?)?.toInt() ?? 0,
      tutorialName: tutorial['name'] as String? ?? 'Tutorial',
      role: json['role'] as String? ?? '',
      expiresAt: _parseDate(json['expires_at']),
    );
  }

  static DateTime? _parseDate(Object? value) {
    return value is String ? DateTime.tryParse(value) : null;
  }
}

class AcceptedTutorialMembership {
  const AcceptedTutorialMembership({
    required this.tutorialId,
    required this.tutorialName,
    required this.role,
    required this.status,
  });

  final int tutorialId;
  final String tutorialName;
  final String role;
  final String status;

  factory AcceptedTutorialMembership.fromJson(Map<String, dynamic> json) {
    return AcceptedTutorialMembership(
      tutorialId: (json['tutorial_id'] as num).toInt(),
      tutorialName: json['tutorial_name'] as String? ?? 'Tutorial',
      role: json['role'] as String? ?? '',
      status: json['status'] as String? ?? '',
    );
  }
}
