enum UserRole {
  user,
  apoteker,
  pegawai,
  admin,
}

extension UserRoleExtension on UserRole {
  String get label {
    switch (this) {
      case UserRole.user:
        return 'Pengguna';
      case UserRole.apoteker:
        return 'Apoteker';
      case UserRole.pegawai:
        return 'Pegawai';
      case UserRole.admin:
        return 'Admin';
    }
  }

  String get subtitle {
    switch (this) {
      case UserRole.user:
        return 'Pelanggan ApoteKita';
      case UserRole.apoteker:
        return 'Tenaga Kefarmasian & Konsultasi';
      case UserRole.pegawai:
        return 'Staf Operasional & Kasir Apotek';
      case UserRole.admin:
        return 'Administrator Sistem ApoteKita';
    }
  }

  static UserRole fromString(String? raw) {
    switch (raw?.toLowerCase().trim()) {
      case 'admin':
        return UserRole.admin;
      case 'apoteker':
        return UserRole.apoteker;
      case 'pegawai':
        return UserRole.pegawai;
      default:
        return UserRole.user;
    }
  }
}

class User {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String address;
  final String? photoUrl;
  final UserRole role;
  final List<String> allergies;
  final bool isActive;

  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.address = '',
    this.photoUrl,
    this.role = UserRole.user,
    this.allergies = const [],
    this.isActive = true,
  });

  /// Factory untuk membuat User dari Map (Firestore / lokal)
  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      address: map['address'] ?? '',
      photoUrl: map['photoUrl'],
      role: UserRoleExtension.fromString(map['role']?.toString()),
      allergies: map['allergies'] is List
          ? List<String>.from(map['allergies'])
          : const [],
      isActive: map['isActive'] != false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
      if (photoUrl != null) 'photoUrl': photoUrl,
      'role': role.name,
      'allergies': allergies,
      'isActive': isActive,
    };
  }

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? address,
    String? photoUrl,
    UserRole? role,
    List<String>? allergies,
    bool? isActive,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
      allergies: allergies ?? this.allergies,
      isActive: isActive ?? this.isActive,
    );
  }
}
