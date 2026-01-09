// lib/domain/usecases/get_run_metrics.dart

// ⚠️ Lembre-se de corrigir a importação do Repositório para o caminho relativo correto:
import '../repositories/run_repository.dart'; 

class RunMetrics {
  final double totalDistanceKm;
  final String avgPace;

  RunMetrics({required this.totalDistanceKm, required this.avgPace});
}

class GetRunMetrics {
  final RunRepository repository;

  GetRunMetrics(this.repository);

  Future<RunMetrics> call() async {
    final runs = await repository.getTodasRuns();

    if (runs.isEmpty) {
      return RunMetrics(totalDistanceKm: 0.0, avgPace: '0:00 min/km');
    }

    // 1. CÁLCULO DA DISTÂNCIA TOTAL (De metros para Km)
    final totalDistanceMeters = runs.fold<double>(
        0.0, (sum, run) => sum + run.distanceMeters);
    final totalDistanceKm = totalDistanceMeters / 1000.0;

    // 2. CÁLCULO DO RITMO MÉDIO
    final totalDurationInSeconds = runs.fold<int>(
        0, (sum, run) => sum + run.durationSeconds);
    
    String avgPace;
    if (totalDistanceKm > 0) {
      final totalMinutes = totalDurationInSeconds / 60.0;
      final pace = totalMinutes / totalDistanceKm; // Ritmo em min/km
      
      final minutes = pace.floor();
      final seconds = ((pace - minutes) * 60).round();
      
      avgPace = '$minutes:${seconds.toString().padLeft(2, '0')} min/km';
    } else {
      avgPace = '0:00 min/km';
    }

    return RunMetrics(
        totalDistanceKm: totalDistanceKm, avgPace: avgPace);
  }
}