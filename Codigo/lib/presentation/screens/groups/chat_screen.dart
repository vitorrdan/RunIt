import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/data/models/message_model.dart';
import 'package:runit/data/repositories/chat_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
class ChatScreen extends StatefulWidget {
  final String communityId;
  final String communityTitle;

  const ChatScreen({
    super.key,
    required this.communityId,
    required this.communityTitle,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ChatRepository _chatRepository = ChatRepository();
  final String currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

  // --- NOVA FUNÇÃO: Adicionar pessoa por e-mail ---
  void _showAddMemberDialog() {
    final emailController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Adicionar Membro"),
          content: TextField(
            controller: emailController,
            decoration: const InputDecoration(labelText: "E-mail do usuário"),
            keyboardType: TextInputType.emailAddress,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancelar"),
            ),
            ElevatedButton(
              onPressed: () async {
                final email = emailController.text.trim();
                if (email.isNotEmpty) {
                  await _addPersonToGroup(email);
                  if (mounted) Navigator.pop(context);
                }
              },
              child: const Text("Adicionar"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addPersonToGroup(String email) async {
    try {
      // 1. Busca o usuário pelo e-mail na coleção 'users'
      final userQuery = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();

      if (userQuery.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Usuário não encontrado!")),
        );
        return;
      }

      final userDoc = userQuery.docs.first;
      final newMemberId = userDoc['uid'];

      // 2. Adiciona o ID dele ao array 'members' do grupo e incrementa o contador
      await FirebaseFirestore.instance.collection('communities').doc(widget.communityId).update({
        'members': FieldValue.arrayUnion([newMemberId]),
        'memberCount': FieldValue.increment(1),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("$email adicionado com sucesso!")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erro ao adicionar: $e")),
      );
    }
  }
  // ------------------------------------------------

  void _sendMessage() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    _chatRepository.sendMessage(
      communityId: widget.communityId,
      text: text,
      userId: currentUserId,
      userName: 'Usuário',
    );
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: AppBar(
        title: Text(widget.communityTitle),
        actions: [
          // Botão para adicionar pessoas
          IconButton(
            icon: const Icon(Icons.person_add),
            tooltip: 'Adicionar Pessoa',
            onPressed: _showAddMemberDialog,
          ),
          // Botão de notificações antigo (opcional manter)
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () {
              // Aqui você poderia mostrar a lista de membros do grupo
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _chatRepository.getMessagesStream(widget.communityId),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text("Erro ao carregar chat"));
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) return const Center(child: Text("Diga olá!"));

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16.0),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final message = MessageModel.fromDocument(docs[index], currentUserId);
                    return _MessageBubble(message: message);
                  },
                );
              },
            ),
          ),
          _MessageComposer(controller: _controller, onSend: _sendMessage),
        ],
      ),
    );
  }
}
class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final MessageModel message;

  @override
  Widget build(BuildContext context) {
    final bool isMe = message.isMe;
    final alignment = isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final bubbleColor = isMe ? AppColors.accentRed : AppColors.white;
    final textColor = isMe ? Colors.white : AppColors.darkBlue;
    final borderRadius = isMe
        ? const BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20), bottomLeft: Radius.circular(20))
        : const BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20), bottomRight: Radius.circular(20));

    return Column(
      crossAxisAlignment: alignment,
      children: [
        // Mostra o nome de quem enviou se não for eu
        if (!isMe)
          Padding(
            padding: const EdgeInsets.only(left: 4.0, bottom: 2),
            child: Text(
              message.senderName,
              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
            ),
          ),
        Card(
          elevation: 2,
          shadowColor: Colors.black.withOpacity(0.1),
          color: bubbleColor,
          shape: RoundedRectangleBorder(borderRadius: borderRadius),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            child: Text(message.text, style: TextStyle(color: textColor)),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _MessageComposer extends StatelessWidget {
  const _MessageComposer({required this.controller, required this.onSend});
  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            spreadRadius: 5,
            blurRadius: 7,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'Digite sua mensagem...',
                border: InputBorder.none,
              ),
              // Permite enviar apertando "Enter" no teclado
              onSubmitted: (_) => onSend(),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.send),
            color: AppColors.primaryOrange,
            onPressed: onSend,
          ),
        ],
      ),
    );
  }
}