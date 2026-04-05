class UserEntity {
  final String id;
  final String name;
  final String email;
  final String? phone;
  final String role; // user | conductor | business | admin
  final String? bloodType;
  final String? allergies;
  final String? avatarUrl;

  const UserEntity({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    required this.role,
    this.bloodType,
    this.allergies,
    this.avatarUrl,
  });

  bool get isConductor => role == 'conductor';
  bool get isAdmin => role == 'admin';
  bool get isUser => role == 'user';
  bool get isBusiness => role == 'business';
}
