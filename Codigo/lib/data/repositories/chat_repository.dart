import 'package:cloud_firestore/cloud_firestore.dart';

class ChatRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Retorna o fluxo de mensagens de uma comunidade específica
  Stream<QuerySnapshot> getMessagesStream(String communityId) {
    return _firestore
        .collection('communities')
        .doc(communityId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Função para enviar uma nova mensagem
  Future<void> sendMessage({
    required String communityId,
    required String text,
    required String userId,
    required String userName, // Opcional: pode pegar do Auth se tiver perfil completo
  }) async {
    // 1. Salva a mensagem na subcoleção
    await _firestore
        .collection('communities')
        .doc(communityId)
        .collection('messages')
        .add({
      'text': text,
      'senderId': userId,
      'senderName': userName,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 2. Atualiza a mensagem recente na capa do grupo
    await _firestore.collection('communities').doc(communityId).update({
      'lastMessage': '$userName: $text',
      'lastMessageTime': FieldValue.serverTimestamp(),
    });
  }
}