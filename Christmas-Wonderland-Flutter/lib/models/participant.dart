class Participant {
  final int id;
  final String name;
  final String? role;

  const Participant({
    required this.id,
    required this.name,
    this.role,
  });

  factory Participant.fromJson(Map<String, dynamic> json) {
    return Participant(
      id: json['id'] as int,
      name: json['name'] as String,
      role: json['role'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (role != null) 'role': role,
      };
}
