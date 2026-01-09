import 'package:runit/data/models/user_model.dart';
import 'package:runit/data/repositories/sqlite/database_helper.dart';
import 'package:sqflite/sqflite.dart';

/// Repository responsável por manter os dados de usuário em SQLite para uso offline.
class LocalUserRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Future<void> upsertUser(UserModel user) async {
    if (user.id == null) throw ArgumentError('user.id is required for local storage');
    final db = await _dbHelper.database;
    await db.insert('users', user.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<UserModel?> getUserById(String id) async {
    final db = await _dbHelper.database;
    final rows = await db.query('users', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return UserModel.fromMap(rows.first);
  }

  Future<UserModel?> getUserByEmail(String email) async {
    final db = await _dbHelper.database;
    final rows = await db.query('users', where: 'email = ?', whereArgs: [email]);
    if (rows.isEmpty) return null;
    return UserModel.fromMap(rows.first);
    }
}