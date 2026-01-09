// lib/services/auth_service.dart
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Método que retorna o ID do usuário atualmente logado.
  // Se ninguém estiver logado, retorna null.
  String? getCurrentUserId() {
    return _auth.currentUser?.uid;
  }
}