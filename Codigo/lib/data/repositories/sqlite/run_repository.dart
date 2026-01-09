import 'package:runit/data/models/run_model.dart';
import 'package:runit/data/models/run_point_model.dart';
import 'package:runit/data/models/conquered_area_model.dart';
import 'package:runit/data/repositories/sqlite/database_helper.dart';
import 'package:runit/data/models/run_stats.dart';

class RunRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Future<int> insertRunWithDetails({
    required RunModel run,
    required List<RunPointModel> points,
    required List<ConqueredAreaModel> areas,
  }) async {
    final db = await _dbHelper.database;
    return await db.transaction<int>((txn) async {
      final runId = await txn.insert('runs', run.toMap());
      for (final point in points) {
        await txn.insert('run_points', {
          ...point.toMap(),
          'run_id': runId,
        });
      }
      for (final area in areas) {
        await txn.insert('conquered_areas', {
          ...area.toMap(),
          'run_id': runId,
        });
      }
      return runId;
    });
  }

  Future<List<ConqueredAreaModel>> getAllConqueredAreas() async {
    final db = await _dbHelper.database;
    final maps = await db.query('conquered_areas');
    return maps.map((e) => ConqueredAreaModel.fromMap(e)).toList();
  }

  Future<RunStats> getRunStats() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('SELECT COUNT(*) cnt, IFNULL(SUM(distance_meters),0) dist, IFNULL(SUM(duration_seconds),0) secs FROM runs');
    if (rows.isEmpty) return RunStats.empty();
    final r = rows.first;
    final count = (r['cnt'] as num).toInt();
    final distKm = ((r['dist'] as num).toDouble()) / 1000.0;
    final secs = (r['secs'] as num).toInt();
    return RunStats(runsCount: count, totalDistanceKm: distKm, totalDuration: Duration(seconds: secs));
  }
  /// Soma a distância percorrida por um usuário a partir de uma data (inclusive).
  /// Útil para rankings semanais/quinzenais sem precisar carregar todas as corridas.
  Future<double> getTotalDistanceSince(String userId, DateTime since) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT IFNULL(SUM(distance_meters), 0) AS dist FROM runs WHERE user_id = ? AND start_time >= ?',
      [userId, since.toIso8601String()],
    );
    if (rows.isEmpty) return 0.0;
    return (rows.first['dist'] as num).toDouble();
  }

  Future<List<RunModel>> getRunsByUser(String userId, {int? limit}) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'runs',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'end_time DESC',
      limit: limit,
    );
    return maps.map((e) => RunModel.fromMap(e)).toList();
  }

  Future<List<ConqueredAreaModel>> getConqueredAreasByRunId(int runId) async {
    final db = await _dbHelper.database;
    final maps = await db.query('conquered_areas', where: 'run_id = ?', whereArgs: [runId]);
    return maps.map((e) => ConqueredAreaModel.fromMap(e)).toList();
  }

  /// Uso administrativo: remove todas as corridas e áreas locais.
  Future<void> deleteAllRunsAndAreas() async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await txn.delete('run_points');
      await txn.delete('conquered_areas');
      await txn.delete('runs');
    });
  }
}
