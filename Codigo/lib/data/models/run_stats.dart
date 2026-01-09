///
/// Arquivo: data/models/run_stats.dart
/// Descrição: Estrutura de agregados das corridas (totais).

class RunStats {
  final int runsCount;
  final double totalDistanceKm;
  final Duration totalDuration;

  const RunStats({
    required this.runsCount,
    required this.totalDistanceKm,
    required this.totalDuration,
  });

  static RunStats empty() => const RunStats(runsCount: 0, totalDistanceKm: 0.0, totalDuration: Duration.zero);
}

