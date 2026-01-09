// lib/domain/repositories/run_repository.dart
import '../../data/models/run_model.dart';
import '../../data/models/conquered_area_model.dart';

abstract class RunRepository {
  Future<List<RunModel>> getTodasRuns();
  Future<void> saveRun(RunModel run);
  
  // NOVO MÉTODO: Obter áreas conquistadas por ID da corrida
  Future<List<ConqueredAreaModel>> getConqueredAreasByRunId(String runFirebaseId); // Usaremos String (ID do Firebase)
}