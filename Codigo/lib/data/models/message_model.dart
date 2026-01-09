import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  final String id;
  final String text;
  final String senderId;
  final String senderName;
  final Timestamp createdAt;
  final bool isMe; // Calculado em tempo de execução

  MessageModel({
    required this.id,
    required this.text,
    required this.senderId,
    required this.senderName,
    required this.createdAt,
    required this.isMe,
  });

  // Factory para criar o objeto a partir do Firebase
  factory MessageModel.fromDocument(DocumentSnapshot doc, String currentUserId) {
    final data = doc.data() as Map<String, dynamic>;
    return MessageModel(
      id: doc.id,
      text: data['text'] ?? '',
      senderId: data['senderId'] ?? '',
      senderName: data['senderName'] ?? 'Usuário',
      createdAt: data['createdAt'] ?? Timestamp.now(),
      isMe: (data['senderId'] == currentUserId),
    );
  }
}