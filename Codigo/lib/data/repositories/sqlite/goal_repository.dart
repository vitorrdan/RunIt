// lib/data/repositories/sqlite/goal_repository.dart

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:runit/data/models/goal_model.dart';

class GoalRepository {
  // --- Padrão Singleton ---
  // (Isso garante que teremos apenas UMA instância
  // do banco de dados aberta no app)
  GoalRepository._privateConstructor();
  static final GoalRepository instance = GoalRepository._privateConstructor();

  static Database? _database;
  static const String _tableName = 'goals';
  static const int _dbVersion = 2; // adiciona coluna 'type'

  // Getter para o banco de dados
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  // --- Inicialização ---
  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'runit_database.db');
    // Você pode usar o mesmo nome de banco do RunRepository
    // para ter tudo em um só arquivo .db

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  // --- Criar a Tabela ---
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tableName(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        subtitle TEXT NOT NULL,
        targetValue REAL NOT NULL,
        currentValue REAL NOT NULL,
        sortOrder INTEGER NOT NULL,
        type TEXT NOT NULL DEFAULT 'distanceKm'
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute("ALTER TABLE $_tableName ADD COLUMN type TEXT NOT NULL DEFAULT 'distanceKm'");
    }
  }

  // --- OPERAÇÕES (CRUD) ---

  // CREATE (Insert)
  // Retorna o ID da nova meta criada
  Future<int> insert(Goal goal) async {
    Database db = await instance.database;
    return await db.insert(_tableName, goal.toMap());
  }

  // READ (Get all)
  // Pega todas as metas, ordenadas pela nossa 'sortOrder'
  Future<List<Goal>> getGoals() async {
    Database db = await instance.database;
    final List<Map<String, dynamic>> maps =
    await db.query(_tableName, orderBy: 'sortOrder ASC');

    return List.generate(maps.length, (i) {
      return Goal.fromMap(maps[i]);
    });
  }

  // UPDATE
  Future<int> update(Goal goal) async {
    Database db = await instance.database;
    return await db.update(
      _tableName,
      goal.toMap(),
      where: 'id = ?',
      whereArgs: [goal.id],
    );
  }

  // DELETE
  Future<int> delete(int id) async {
    Database db = await instance.database;
    return await db.delete(
      _tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // FUNÇÃO ESPECIAL PARA REORDENAR
  // (Atualiza a ordem de todas as metas de uma vez)
  Future<void> updateGoalsOrder(List<Goal> goals) async {
    Database db = await instance.database;
    // Usamos um "batch" para fazer várias
    // operações de uma vez, o que é muito mais rápido
    Batch batch = db.batch();
    for (int i = 0; i < goals.length; i++) {
      final goal = goals[i];
      goal.sortOrder = i; // Atualiza a ordem no objeto
      batch.update(
        _tableName,
        {'sortOrder': i},
        where: 'id = ?',
        whereArgs: [goal.id],
      );
    }
    await batch.commit();
  }

  // Integração com corridas: aplicar progresso a cada corrida salva
  Future<void> applyRunProgress({
    required double distanceMeters,
    required int durationSeconds,
  }) async {
    final db = await instance.database;
    final goals = await getGoals();

    final double addKm = distanceMeters / 1000.0;
    final double addHours = durationSeconds / 3600.0;

    final batch = db.batch();
    for (final g in goals) {
      double inc = 0.0;
      switch (g.type) {
        case GoalType.distanceKm:
          inc = addKm;
          break;
        case GoalType.runsCount:
          // garante valor inteiro
          g.currentValue = g.currentValue.floorToDouble();
          inc = 1.0;
          break;
        case GoalType.durationH:
          inc = addHours;
          break;
      }
      final newValue = g.currentValue + inc;
      g.currentValue = newValue;
      batch.update(
        _tableName,
        {'currentValue': g.currentValue},
        where: 'id = ?',
        whereArgs: [g.id],
      );
    }
    await batch.commit(noResult: true);
  }
}
