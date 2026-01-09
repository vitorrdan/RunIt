import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static const _dbName = 'runit.db';
  static const _dbVersion = 10;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, _dbName);
    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  FutureOr<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        created_at TEXT NOT NULL,
        avatar_base64 TEXT,
        bio TEXT,
        location TEXT,
        birthdate TEXT,
        gender TEXT,
        phone TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        start_time TEXT NOT NULL,
        end_time TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL,
        distance_meters REAL NOT NULL,
        average_speed_kmh REAL NOT NULL,
        screenshot_path TEXT,
        points INTEGER NOT NULL DEFAULT 0,
        user_id TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE run_points (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        run_id INTEGER NOT NULL,
        timestamp TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        speed_mps REAL NOT NULL,
        sequence INTEGER NOT NULL,
        FOREIGN KEY(run_id) REFERENCES runs(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE conquered_areas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        run_id INTEGER NOT NULL,
        polygon_json TEXT NOT NULL,
        area_m2 REAL NOT NULL,
        user_id TEXT,
        FOREIGN KEY(run_id) REFERENCES runs(id) ON DELETE CASCADE
      )
    ''');
  }

  FutureOr<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE runs ADD COLUMN points INTEGER NOT NULL DEFAULT 0');
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS users (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          email TEXT NOT NULL UNIQUE,
          password TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 4) {
      await db.execute('ALTER TABLE users ADD COLUMN avatar_base64 TEXT');
      await db.execute('ALTER TABLE users ADD COLUMN bio TEXT');
      await db.execute('ALTER TABLE users ADD COLUMN location TEXT');
      await db.execute('ALTER TABLE users ADD COLUMN birthdate TEXT');
      await db.execute('ALTER TABLE users ADD COLUMN gender TEXT');
      await db.execute('ALTER TABLE users ADD COLUMN phone TEXT');
    }
    if (oldVersion < 5) {
      await db.execute('ALTER TABLE conquered_areas ADD COLUMN user_id INTEGER');
    }
    if (oldVersion < 6) {
      await db.execute('ALTER TABLE runs ADD COLUMN user_id INTEGER');
    }
    if (oldVersion < 7) {
      await db.execute('ALTER TABLE runs ADD COLUMN user_uid TEXT');
      await db.execute('ALTER TABLE conquered_areas ADD COLUMN user_uid TEXT');
    }
    if (oldVersion < 8) {
      await db.execute('UPDATE runs SET user_id = user_uid WHERE user_uid IS NOT NULL');
      await db.execute('UPDATE conquered_areas SET user_id = user_uid WHERE user_uid IS NOT NULL');
    }
    if (oldVersion < 9) {
      // Não há usuários legados a manter; limpamos registros anteriores
      // para garantir que apenas cadastros novos com UID sejam usados.
      await db.delete('run_points');
      await db.delete('conquered_areas');
      await db.delete('runs');
      await db.delete('users');
    }
    if (oldVersion < 10) {
      await db.execute('DROP TABLE IF EXISTS users');
      await db.execute('''
        CREATE TABLE users (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          email TEXT NOT NULL UNIQUE,
          password_hash TEXT NOT NULL,
          created_at TEXT NOT NULL,
          avatar_base64 TEXT,
          bio TEXT,
          location TEXT,
          birthdate TEXT,
          gender TEXT,
          phone TEXT
        )
      ''');
    }
  }
}