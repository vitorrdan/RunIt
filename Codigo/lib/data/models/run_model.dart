import 'dart:convert';

class RunModel {
  final int? id;
  final DateTime startTime;
  final DateTime endTime;
  final int durationSeconds;
  final double distanceMeters;
  final double averageSpeedKmh;
  final String? screenshotPath;
  final int points;
  final String? userId;

  RunModel({
    this.id,
    required this.startTime,
    required this.endTime,
    required this.durationSeconds,
    required this.distanceMeters,
    required this.averageSpeedKmh,
    this.screenshotPath,
    this.points = 0,
    this.userId,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'start_time': startTime.toIso8601String(),
        'end_time': endTime.toIso8601String(),
        'duration_seconds': durationSeconds,
        'distance_meters': distanceMeters,
        'average_speed_kmh': averageSpeedKmh,
        'screenshot_path': screenshotPath,
        'points': points,
        'user_id': userId,
      };

  static RunModel fromMap(Map<String, dynamic> map) => RunModel(
        id: map['id'] as int?,
        startTime: DateTime.parse(map['start_time'] as String),
        endTime: DateTime.parse(map['end_time'] as String),
        durationSeconds: (map['duration_seconds'] as num).toInt(),
        distanceMeters: (map['distance_meters'] as num).toDouble(),
        averageSpeedKmh: (map['average_speed_kmh'] as num).toDouble(),
        screenshotPath: map['screenshot_path'] as String?,
        points: (map['points'] as num?)?.toInt() ?? 0,
        userId: map['user_id']?.toString(),
      );

  String toJson() => jsonEncode(toMap());
}
