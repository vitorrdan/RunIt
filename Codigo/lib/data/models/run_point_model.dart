class RunPointModel {
  final int? id;
  final int? runId;
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final double speedMps;
  final int sequence;

  RunPointModel({
    this.id,
    this.runId,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    required this.speedMps,
    required this.sequence,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'run_id': runId,
        'timestamp': timestamp.toIso8601String(),
        'latitude': latitude,
        'longitude': longitude,
        'speed_mps': speedMps,
        'sequence': sequence,
      };

  static RunPointModel fromMap(Map<String, dynamic> map) => RunPointModel(
        id: map['id'] as int?,
        runId: map['run_id'] as int?,
        timestamp: DateTime.parse(map['timestamp'] as String),
        latitude: (map['latitude'] as num).toDouble(),
        longitude: (map['longitude'] as num).toDouble(),
        speedMps: (map['speed_mps'] as num).toDouble(),
        sequence: (map['sequence'] as num).toInt(),
      );
}

