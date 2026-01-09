// Este arquivo implementa a tela de ranking, onde os usuários podem ver sua classificação
// em diferentes categorias e comparar seu desempenho com outros.

import 'package:flutter/material.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/presentation/screens/notification/notification_screen.dart';

// A tela de ranking.
class RankingScreen extends StatelessWidget {
  const RankingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Classificação'),
        leading: const Icon(Icons.arrow_back_ios, color: AppColors.darkBlue),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => NotificationScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildPerformanceCard(),
            const SizedBox(height: 20),
            _buildLeaderboardCard(),
          ],
        ),
      ),
    );
  }

  // Card superior: Gráfico de desempenho e informações do usuário.
  Widget _buildPerformanceCard() {
    return Card(
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.1),
      color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Container(
                height: 120,
                // Placeholder para o gráfico.
                child: const Center(child: Text('Placeholder Gráfico')),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 1,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircleAvatar(
                    radius: 30,
                    backgroundImage: NetworkImage('https://i.pravatar.cc/150?img=1'),
                  ),
                  const SizedBox(height: 8),
                  _buildInfoRow(Icons.local_fire_department, 'Sequência:', '6'),
                  _buildInfoRow(Icons.flag, 'Meta:', '4'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Linha de informação (ícone + texto + valor).
  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: AppColors.primaryOrange),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 12)),
          const SizedBox(width: 4),
          Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // Card inferior: Pódio e botões de filtro.
  Widget _buildLeaderboardCard() {
    return Card(
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.1),
      color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Container(
                height: 140,
                // Placeholder para o pódio.
                child: const Center(child: Text('Placeholder Pódio')),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 1,
              child: Column(
                children: [
                  _buildFilterButton('Caminhada', isSelected: true),
                  _buildFilterButton('Corrida'),
                  _buildFilterButton('Pedalada'),
                  _buildFilterButton('Faculdade'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Botão de filtro customizado.
  Widget _buildFilterButton(String text, {bool isSelected = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: ElevatedButton(
        onPressed: () {},
        style: ElevatedButton.styleFrom(
          backgroundColor: isSelected ? AppColors.accentRed : AppColors.lightBackground,
          foregroundColor: isSelected ? Colors.white : AppColors.darkBlue,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: Text(text, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}