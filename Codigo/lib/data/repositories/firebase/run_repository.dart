import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:runit/data/models/conquered_area_model.dart';
import 'package:runit/data/models/run_model.dart';
import 'package:runit/data/models/run_point_model.dart';

class FirebaseRunRepository {
  final _runsCollection = FirebaseFirestore.instance.collection('runs');

  Future<void> createRunWithDetails({
    required RunModel run,
    required List<RunPointModel> points,
    required List<ConqueredAreaModel> areas,
  }) async {
    final uid = run.userId;
    if (uid == null || uid.isEmpty) {
      throw ArgumentError('run.userId is required to sync run to Firestore');
    }

    final runData = {
      'user_id': uid,
      'start_time': run.startTime.toIso8601String(),
      'end_time': run.endTime.toIso8601String(),
      'duration_seconds': run.durationSeconds,
      'distance_meters': run.distanceMeters,
      'average_speed_kmh': run.averageSpeedKmh,
      'screenshot_path': run.screenshotPath,
      'points': run.points,
      'created_at': FieldValue.serverTimestamp(),
    };

    print('[FirebaseRunRepository] Creating run for uid=$uid');
    final runDoc = await _runsCollection.add(runData);
    print('[FirebaseRunRepository] Run created with id=${runDoc.id}');

    final pointsBatch = FirebaseFirestore.instance.batch();
    for (final point in points) {
      final ref = runDoc.collection('points').doc();
      pointsBatch.set(ref, {
        'timestamp': point.timestamp.toIso8601String(),
        'latitude': point.latitude,
        'longitude': point.longitude,
        'speed_mps': point.speedMps,
        'sequence': point.sequence,
      });
    }

    final areasBatch = FirebaseFirestore.instance.batch();
    for (final area in areas) {
      final ref = runDoc.collection('conquered_areas').doc();
      areasBatch.set(ref, {
        'polygon': area.points,
        'area_m2': area.areaM2,
        'user_id': uid,
      });
    }

    await pointsBatch.commit();
    await areasBatch.commit();
  }

  /// Uso administrativo: apaga TODAS as corridas e subcoleções.
  Future<void> deleteAllRunsAdmin() async {
    final snap = await _runsCollection.get();
    for (final doc in snap.docs) {
      // Remove subcoleções em batches pequenos
      final points = await doc.reference.collection('points').get();
      for (final p in points.docs) {
        await p.reference.delete();
      }
      final areas = await doc.reference.collection('conquered_areas').get();
      for (final a in areas.docs) {
        await a.reference.delete();
      }
      await doc.reference.delete();
    }
  }
  /// Retorna a soma das distâncias de um usuário desde a data [since].
  /// Auxilia cenários de ranking (ex.: últimos 7 dias) usando dados sincronizados.
  Future<double> getTotalDistanceSince(String userId, DateTime since) async {
    final snap = await _runsCollection
        .where('user_id', isEqualTo: userId)
        .where('start_time', isGreaterThanOrEqualTo: since.toIso8601String())
        .get();

    double total = 0.0;
    for (final doc in snap.docs) {
      final data = doc.data();
      total += (data['distance_meters'] as num?)?.toDouble() ?? 0.0;
    }
    return total;
  }
  /// Recupera as corridas sincronizadas de um determinado usuário (não apenas o logado).
  Future<List<RunModel>> getRunsByUser(String userId, {int? limit}) async {
    var query = _runsCollection
        .where('user_id', isEqualTo: userId)
        .orderBy('start_time', descending: true);

    if (limit != null) {
      query = query.limit(limit);
    }

    final snap = await query.get();
    return snap.docs.map((doc) {
      final data = doc.data();
      return RunModel(
        id: null,
        startTime: DateTime.parse(data['start_time'] as String),
        endTime: DateTime.parse(data['end_time'] as String),
        durationSeconds: (data['duration_seconds'] as num).toInt(),
        distanceMeters: (data['distance_meters'] as num).toDouble(),
        averageSpeedKmh: (data['average_speed_kmh'] as num).toDouble(),
        screenshotPath: data['screenshot_path'] as String?,
        points: (data['points'] as num?)?.toInt() ?? 0,
        userId: data['user_id']?.toString(),
      );
    }).toList();
  }
}
