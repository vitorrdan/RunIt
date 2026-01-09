import 'dart:convert';

class ConqueredAreaModel {
  final int? id;
  final int? runId;
  final List<Map<String, double>> points; // [{lat: .., lng: ..}, ...]
  final double areaM2;
  final String? userId;

  ConqueredAreaModel({
    this.id,
    this.runId,
    required this.points,
    required this.areaM2,
    this.userId,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'run_id': runId,
        'polygon_json': jsonEncode(points),
        'area_m2': areaM2,
        'user_id': userId,
      };

  static ConqueredAreaModel fromMap(Map<String, dynamic> map) => ConqueredAreaModel(
        id: map['id'] as int?,
        runId: map['run_id'] as int?,
        points: (jsonDecode(map['polygon_json'] as String) as List)
            .map((e) => {
                  'lat': (e['lat'] as num).toDouble(),
                  'lng': (e['lng'] as num).toDouble(),
                })
            .toList(),
        areaM2: (map['area_m2'] as num).toDouble(),
        userId: map['user_id']?.toString(),
      );
}

