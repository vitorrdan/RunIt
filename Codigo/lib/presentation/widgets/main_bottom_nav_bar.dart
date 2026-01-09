// Este arquivo implementa a barra de navegação inferior principal da aplicação,
// que permite a navegação entre as seções principais do app.

import 'package:flutter/material.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/presentation/widgets/animated_nav_item.dart';

// A barra de navegação inferior principal.
class MainBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final Function(int) onItemTapped;

  const MainBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onItemTapped,
  });

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 8.0,
      color: AppColors.white,
      elevation: 10.0,
      child: Row(
        children: [
          // Itens da Esquerda
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                AnimatedNavItem(
                  icon: Icons.home,
                  title: "Início",
                  isSelected: currentIndex == 0,
                  onTap: () => onItemTapped(0),
                  selectedColor: AppColors.primaryOrange,
                ),
                AnimatedNavItem(
                  icon: Icons.group,
                  title: "Grupos",
                  isSelected: currentIndex == 1,
                  onTap: () => onItemTapped(1),
                  selectedColor: AppColors.primaryOrange,
                ),
              ],
            ),
          ),
          // Espaço para o FloatingActionButton
          const SizedBox(width: 60),
          // Itens da Direita
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                AnimatedNavItem(
                  icon: Icons.emoji_events,
                  title: "Ranking",
                  isSelected: currentIndex == 2,
                  onTap: () => onItemTapped(2),
                  selectedColor: AppColors.primaryOrange,
                ),
                AnimatedNavItem(
                  icon: Icons.person_outline,
                  title: "Perfil",
                  isSelected: currentIndex == 3,
                  onTap: () => onItemTapped(3),
                  selectedColor: AppColors.primaryOrange,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}