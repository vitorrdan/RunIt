// lib/data/repositories/run_repository_impl.dart
import 'package:cloud_firestore/cloud_firestore.dart';

// Importa o Contrato (RunRepository)
import '../../domain/repositories/run_repository.dart';
// Importa o Modelo (RunModel)
import '../../data/models/run_model.dart'; // Corrigido o caminho para '../models/'
// Importa o Serviço de Autenticação para obter o UID
import '../../services/auth_service.dart';
// Corrigido: Adicionada a vírgula e corrigida a importação
import '../../data/models/conquered_area_model.dart'; 

class RunRepositoryImpl implements RunRepository {
 
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

 // ⚠️ Importante: O ID do usuário logado é obtido em tempo real.
 String get _userId {
  final id = _authService.getCurrentUserId();
  if (id == null) {
   throw Exception('Usuário não logado. Não é possível buscar corridas.');
  }
  return id;
 }

// Define a coleção onde as corridas estão salvas. 
 CollectionReference get _runsCollection => 
   _firestore.collection('users').doc(_userId).collection('runs');

 @override
 Future<List<RunModel>> getTodasRuns() async {
  try {
   final snapshot = await _runsCollection
     .orderBy('start_time', descending: true) 
     .get();
          
      // ✅ CORREÇÃO: Lógica para mapear documentos do Firebase para RunModel
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        // Converte Timestamp do Firebase de volta para String/DateTime para o modelo
        final formattedMap = {
          ...data,
          // Converte Timestamp para String ISO 8601 (necessário para o fromMap)
          'start_time': (data['start_time'] as Timestamp).toDate().toIso8601String(),
          'end_time': (data['end_time'] as Timestamp).toDate().toIso8601String(),
        };
        return RunModel.fromMap(formattedMap);
      }).toList();

  } catch (e) {
   print('Erro ao buscar corridas: $e');
   return [];
  }
 }

 @override
 Future<void> saveRun(RunModel run) async {
  final runMap = run.toMap();
  
  final firestoreMap = {
   ...runMap,
   // Converte DateTime para o formato nativo do Firestore
   'start_time': Timestamp.fromDate(run.startTime),
   'end_time': Timestamp.fromDate(run.endTime),
  };

  await _runsCollection.add(firestoreMap);
 }

@override
  Future<List<ConqueredAreaModel>> getConqueredAreasByRunId(String runFirebaseId) async {
  try {
   // 1. Acessa a subcoleção de áreas conquistadas da corrida específica.
   final areasCollection = _firestore
     .collection('users')
     .doc(_userId)
     .collection('runs')
     .doc(runFirebaseId)
     .collection('conquered_areas');

   final snapshot = await areasCollection.get();

   // 2. Mapeia os documentos do Firebase para o ConqueredAreaModel.
   return snapshot.docs.map((doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ConqueredAreaModel.fromMap(data); 
   }).toList();

  } catch (e) {
   print('Erro ao buscar áreas conquistadas no Firebase para $runFirebaseId: $e');
   return [];
  }
  }
}