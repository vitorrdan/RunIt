import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:runit/data/models/user_model.dart';
import 'package:runit/data/repositories/sqlite/user_repository.dart';

class UserRepository {
  final _users = FirebaseFirestore.instance.collection('users');
  final LocalUserRepository _local = LocalUserRepository();

  String hashPassword(String password) {
    final bytes = utf8.encode(password);
    return sha256.convert(bytes).toString();
  }

  Future<UserModel> createUser(UserModel user, {required String plainPassword}) async {
    final existing = await getUserByEmail(user.email, preferLocal: false);
    if (existing != null) {
      throw StateError('email-already-exists');
    }

    final passwordHash = hashPassword(plainPassword);
    final doc = _users.doc();
    final created = user.copyWith(id: doc.id, passwordHash: passwordHash);
    final data = created.toMap();

    print('[UserRepository] Creating user in Firestore for email: ${user.email} (id=${doc.id})');
    await doc.set(data);

    print('[UserRepository] Firestore user created with id: ${doc.id}');
    await _local.upsertUser(created);
    return created;
  }

  Future<UserModel?> getUserById(String id) async {
    final cached = await _local.getUserById(id);
    if (cached != null) return cached;

    final doc = await _users.doc(id).get();
    if (!doc.exists) return null;
    final user = _mapUser(doc.id, doc.data()!);
    await _local.upsertUser(user);
    return user;
  }

  Future<UserModel?> getUserByEmail(String email, {bool preferLocal = true}) async {
    if (preferLocal) {
      final cached = await _local.getUserByEmail(email);
      if (cached != null) return cached;
    }

    final snap = await _users.where('email', isEqualTo: email).limit(1).get();
    if (snap.docs.isEmpty) return null;
    final doc = snap.docs.first;
    final user = _mapUser(doc.id, doc.data());
    await _local.upsertUser(user);
    return user;
  }

  Future<void> updateUser(UserModel user) async {
    if (user.id == null) throw ArgumentError('user.id required');
    final data = user.toMap()..remove('id');
    try {
      await _users.doc(user.id).update(data);
    } catch (_) {
      // Mantemos a gravação local mesmo se o update remoto falhar para uso offline.
    }
    await _local.upsertUser(user);
  }

  Future<UserModel?> authenticate(String email, String password) async {
    final hashed = hashPassword(password);

    final localUser = await _local.getUserByEmail(email);
    if (localUser != null && localUser.passwordHash == hashed) {
      return localUser;
    }

    final remoteUser = await getUserByEmail(email, preferLocal: false);
    if (remoteUser == null) return null;
    if (remoteUser.passwordHash != hashed) return null;

    await _local.upsertUser(remoteUser);
    return remoteUser;
  }

  UserModel _mapUser(String id, Map<String, dynamic> data) {
    return UserModel.fromMap({
      ...data,
      'id': id,
    });
  }
}