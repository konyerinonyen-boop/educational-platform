class TutorialCentre {
  const TutorialCentre({
    required this.id,
    required this.name,
    required this.slug,
    required this.status,
    required this.joiningPolicy,
    this.description,
    this.contactEmail,
    this.contactPhone,
    this.address,
    this.membersCount,
    this.owner,
  });

  final int id;
  final String name;
  final String slug;
  final String status;
  final String joiningPolicy;
  final String? description;
  final String? contactEmail;
  final String? contactPhone;
  final String? address;
  final int? membersCount;
  final TutorialCentreOwner? owner;

  bool get requiresApproval => joiningPolicy == 'approval';

  factory TutorialCentre.fromJson(Map<String, dynamic> json) {
    final Object? owner = json['owner'];

    return TutorialCentre(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      status: json['status'] as String? ?? '',
      joiningPolicy: json['joining_policy'] as String? ?? 'approval',
      description: json['description'] as String?,
      contactEmail: json['contact_email'] as String?,
      contactPhone: json['contact_phone'] as String?,
      address: json['address'] as String?,
      membersCount: (json['members_count'] as num?)?.toInt(),
      owner: owner is Map<String, dynamic>
          ? TutorialCentreOwner.fromJson(owner)
          : null,
    );
  }
}

class TutorialCentreOwner {
  const TutorialCentreOwner({required this.id, required this.name});

  final int id;
  final String name;

  factory TutorialCentreOwner.fromJson(Map<String, dynamic> json) {
    return TutorialCentreOwner(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
    );
  }
}
