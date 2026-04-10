enum UserRole {
  admin,
  user,
  conductor,
  business;

  static UserRole fromString(String role) {
    switch (role) {
      case 'admin': return UserRole.admin;
      case 'conductor': return UserRole.conductor;
      case 'business': return UserRole.business;
      case 'user':
      default: return UserRole.user;
    }
  }

  String get value => name;
}

class UserModel {
  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? phone;
  final String? avatarUrl;
  final String? subscriptionTier;
  final String? bloodType;
  final String? allergies;
  final String? chronicConditions;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.avatarUrl,
    this.subscriptionTier,
    this.bloodType,
    this.allergies,
    this.chronicConditions,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'],
      name: json['name'],
      email: json['email'],
      role: UserRole.fromString(json['role']),
      phone: json['phone'],
      avatarUrl: json['avatarUrl'],
      subscriptionTier: json['subscriptionTier'],
      bloodType: json['bloodType'],
      allergies: json['allergies'],
      chronicConditions: json['chronicConditions'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role.value,
      'phone': phone,
      'avatarUrl': avatarUrl,
      'subscriptionTier': subscriptionTier,
      'bloodType': bloodType,
      'allergies': allergies,
      'chronicConditions': chronicConditions,
    };
  }
}
