// Este arquivo implementa a tela principal da aplicação, que contém a barra de navegação inferior
// e gerencia a exibição das diferentes seções do app (Home, Grupos, Ranking, Perfil).

import 'package:flutter/material.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/presentation/screens/groups/communities_screen.dart';
import 'package:runit/presentation/screens/home/home_screen.dart';
import 'package:runit/presentation/screens/profile/profile_screen.dart';
import 'package:runit/presentation/screens/ranking/ranking_screen.dart';
import 'package:runit/presentation/screens/run/run_page.dart';
import 'package:runit/presentation/widgets/main_bottom_nav_bar.dart';
import 'package:runit/presentation/screens/profile/profile_screen.dart';

class MainScreen extends StatefulWidget {
  // ALTERAÇÃO 1: Adicionar o parâmetro initialIndex
  final int initialIndex;

  const MainScreen({super.key, this.initialIndex = 0}); // 0 é o valor padrão (Home)

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _selectedIndex; // Removido o valor inicial daqui
  Key _homeKey = UniqueKey();

  @override
  void initState() {
    super.initState();
    
    _selectedIndex = widget.initialIndex;
  }
  
  List<Widget> get _pages => <Widget>[
        HomeScreen(key: _homeKey),
        CommunitiesScreen(),
        RankingScreen(),
        ProfileScreen(),
      ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
      if (index == 0) {
        // Recria Home para forçar recarregar dados (goals, runs)
        _homeKey = UniqueKey();
      }
    });
  }

  void _navigateToRunPage() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const RunPage()));
    // Ao voltar da corrida, garante que a Home atualize imediatamente
    setState(() {
      _selectedIndex = 0;
      _homeKey = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _navigateToRunPage,
        heroTag: 'main_run_fab',
        backgroundColor: AppColors.primaryOrange,
        elevation: 4.0,
        shape: const CircleBorder(),
        child: const Icon(Icons.directions_run, color: AppColors.white, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: MainBottomNavBar(
        currentIndex: _selectedIndex,
        onItemTapped: _onItemTapped,
      ),
    );
  }
}
