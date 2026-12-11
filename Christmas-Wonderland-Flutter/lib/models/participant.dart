class Participant {
  final int id;
  final String name;
  final String category;
  final String? role;

  const Participant({
    required this.id,
    required this.name,
    required this.category,
    this.role,
  });

  factory Participant.fromJson(Map<String, dynamic> json) {
    return Participant(
      id: json['id'] as int,
      name: json['name'] as String,
      category: json['category'] as String,
      role: json['role'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        if (role != null) 'role': role,
      };
}
