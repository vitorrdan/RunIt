// lib/data/models/goal_model.dart

// lib/data/models/goal_model.dart

enum GoalType {
  distanceKm, // soma distância da corrida em km
  runsCount,  // conta número de corridas
  durationH,  // soma duração em horas
}

GoalType goalTypeFromString(String? v) {
  switch (v) {
    case 'runsCount':
      return GoalType.runsCount;
    case 'durationH':
      return GoalType.durationH;
    case 'distanceKm':
    default:
      return GoalType.distanceKm;
  }
}

String goalTypeToString(GoalType t) {
  switch (t) {
    case GoalType.runsCount:
      return 'runsCount';
    case GoalType.durationH:
      return 'durationH';
    case GoalType.distanceKm:
      return 'distanceKm';
  }
}

class Goal {
  int? id;
  String title;
  String subtitle;
  double targetValue;
  double currentValue;
  int sortOrder;
  GoalType type;

  Goal({
    this.id,
    required this.title,
    required this.subtitle,
    required this.targetValue,
    this.currentValue = 0.0,
    required this.sortOrder,
    this.type = GoalType.distanceKm,
  });


  double get progressDecimal {
    if (targetValue == 0) return 0.0;
    double progress = currentValue / targetValue;
    return progress.clamp(0.0, 1.0);
  }


  String get progressPercentage {
    final pct = progressDecimal * 100;
    if (pct > 0 && pct < 10) {
      return "${pct.toStringAsFixed(1)}%";
    }
    return "${pct.toStringAsFixed(0)}%";
  }


  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'targetValue': targetValue,
      'currentValue': currentValue,
      'sortOrder': sortOrder,
      'type': goalTypeToString(type),
    };
  }

  factory Goal.fromMap(Map<String, dynamic> map) {
    return Goal(
      id: map['id'] as int?,
      title: map['title'] as String,
      subtitle: map['subtitle'] as String,
      targetValue: (map['targetValue'] as num).toDouble(),
      currentValue: (map['currentValue'] as num).toDouble(),
      sortOrder: (map['sortOrder'] as num).toInt(),
      type: goalTypeFromString(map['type'] as String?),
    );
  }
}
