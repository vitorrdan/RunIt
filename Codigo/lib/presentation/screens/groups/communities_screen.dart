import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/presentation/screens/groups/chat_screen.dart';
import 'package:runit/presentation/screens/notification/notification_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _newGroupController = TextEditingController();

  // Mapeamento simples de ícones para salvar como inteiro no banco
  final List<IconData> _availableIcons = [
    Icons.directions_walk,
    Icons.directions_run,
    Icons.directions_bike,
    Icons.school,
    Icons.fitness_center,
    Icons.pool,
  ];
  int _selectedIconIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Grupos'),
        leading: const Icon(Icons.arrow_back_ios, color: AppColors.darkBlue),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_outlined),
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const NotificationScreen()));
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          children: [
            // BARRA DE BUSCA
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() {}), // Atualiza a tela ao digitar
                decoration: InputDecoration(
                  hintText: 'Buscar grupos...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            // LISTA DE GRUPOS (STREAM BUILDER)
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('communities')
                    .where('members', arrayContains: FirebaseAuth.instance.currentUser?.uid) // FILTRO MÁGICO
                    .orderBy('lastMessageTime', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) return const Center(child: Text("Erro ao carregar grupos"));
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final docs = snapshot.data!.docs;

                  // Filtragem local baseada na busca
                  final filteredDocs = docs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final title = data['title'].toString().toLowerCase();
                    return title.contains(_searchController.text.toLowerCase());
                  }).toList();

                  if (filteredDocs.isEmpty) return const Center(child: Text("Nenhum grupo encontrado"));

                  return ListView.builder(
                    padding: const EdgeInsets.only(top: 8.0),
                    itemCount: filteredDocs.length,
                    itemBuilder: (context, index) {
                      final doc = filteredDocs[index];
                      final data = doc.data() as Map<String, dynamic>;

                      return _CommunityCard(
                        id: doc.id,
                        title: data['title'] ?? 'Sem nome',
                        memberCount: data['memberCount'] ?? 0,
                        lastMessage: data['lastMessage'] ?? '',
                        iconIndex: data['iconIndex'] ?? 0,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      // BOTÃO DE CRIAR GRUPO
      floatingActionButton: FloatingActionButton(
        heroTag: 'communities_fab',
        onPressed: _showCreateGroupDialog,
        backgroundColor: AppColors.primaryOrange,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  void _showCreateGroupDialog() {
    _newGroupController.clear();
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Novo Grupo'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _newGroupController,
                    decoration: const InputDecoration(labelText: 'Nome do Grupo'),
                  ),
                  const SizedBox(height: 16),
                  const Text("Escolha um ícone:"),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    children: List.generate(_availableIcons.length, (index) {
                      return GestureDetector(
                        onTap: () => setStateDialog(() => _selectedIconIndex = index),
                        child: CircleAvatar(
                          backgroundColor: _selectedIconIndex == index
                              ? AppColors.primaryOrange
                              : Colors.grey.shade200,
                          child: Icon(_availableIcons[index],
                              color: _selectedIconIndex == index ? Colors.white : Colors.grey),
                        ),
                      );
                    }),
                  )
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancelar")),
                ElevatedButton(
                  onPressed: () async {
                      await FirebaseFirestore.instance.collection('communities').add({
                      'title': _newGroupController.text.trim(),
                      'iconIndex': _selectedIconIndex,
                      'memberCount': 1,
                      'lastMessage': 'Grupo criado!',
                      'lastMessageTime': FieldValue.serverTimestamp(),
                      // ADICIONE ESTA LINHA ABAIXO PARA VOCÊ SER DONO DO GRUPO:
                      'members': [FirebaseAuth.instance.currentUser!.uid],
                      });

                  },
                  child: const Text("Criar"),
                )
              ],
            );
          },
        );
      },
    );
  }
}

class _CommunityCard extends StatelessWidget {
  final String id;
  final String title;
  final int memberCount;
  final String lastMessage;
  final int iconIndex;

  const _CommunityCard({
    required this.id,
    required this.title,
    required this.memberCount,
    required this.lastMessage,
    required this.iconIndex,
  });

  @override
  Widget build(BuildContext context) {
    // Lista de ícones para recuperar baseado no índice salvo
    final List<IconData> icons = [
      Icons.directions_walk, Icons.directions_run, Icons.directions_bike,
      Icons.school, Icons.fitness_center, Icons.pool,
    ];
    final IconData icon = (iconIndex >= 0 && iconIndex < icons.length) ? icons[iconIndex] : Icons.group;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 5)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => ChatScreen(
                  communityId: id, // Passamos o ID do Firestore
                  communityTitle: title,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(20.0),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                // Ícone
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primaryOrange.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.primaryOrange, size: 28),
                ),
                const SizedBox(width: 16),
                // Infos
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(color: AppColors.darkBlue, fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('$memberCount membros', style: const TextStyle(color: AppColors.grey, fontSize: 14, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      Text(lastMessage, style: const TextStyle(color: AppColors.grey, fontSize: 14), overflow: TextOverflow.ellipsis, maxLines: 1),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, color: AppColors.grey, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}