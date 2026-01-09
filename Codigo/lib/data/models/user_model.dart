import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String? id;
  final String name;
  final String email;
  final String passwordHash;
  final DateTime createdAt;

  // Perfil
  final String? avatarBase64;
  final String? bio;
  final String? location;
  final DateTime? birthdate;
  final String? gender;
  final String? phone;

  const UserModel({
    this.id,
    required this.name,
    required this.email,
    required this.passwordHash,
    required this.createdAt,
    this.avatarBase64,
    this.bio,
    this.location,
    this.birthdate,
    this.gender,
    this.phone,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'email': email,
    'password_hash': passwordHash,
    'created_at': createdAt.toIso8601String(),
    'avatar_base64': avatarBase64,
    'bio': bio,
    'location': location,
    'birthdate': birthdate?.toIso8601String(),
    'gender': gender,
    'phone': phone,
  }..removeWhere((k, v) => v == null);

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? passwordHash,
    DateTime? createdAt,
    String? avatarBase64,
    String? bio,
    String? location,
    DateTime? birthdate,
    String? gender,
    String? phone,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      passwordHash: passwordHash ?? this.passwordHash,
      createdAt: createdAt ?? this.createdAt,
      avatarBase64: avatarBase64 ?? this.avatarBase64,
      bio: bio ?? this.bio,
      location: location ?? this.location,
      birthdate: birthdate ?? this.birthdate,
      gender: gender ?? this.gender,
      phone: phone ?? this.phone,
    );
  }

  static UserModel fromMap(Map<String, dynamic> map) => UserModel(
    id: map['id'] as String?,
    name: map['name'] as String,
    email: map['email'] as String,
    passwordHash: (map['password_hash'] ?? map['password']) as String,
    createdAt: _parseDate(map['created_at']),
    avatarBase64: map['avatar_base64'] as String?,
    bio: map['bio'] as String?,
    location: map['location'] as String?,
    birthdate: map['birthdate'] != null ? DateTime.tryParse(map['birthdate'] as String) : null,
    gender: map['gender'] as String?,
    phone: map['phone'] as String?,
  );

  static DateTime _parseDate(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.parse(raw);
    return DateTime.now();
  }
}