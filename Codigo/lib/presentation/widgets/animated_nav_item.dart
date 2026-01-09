// Este arquivo implementa um item de navegação animado para a barra de navegação inferior.
// Ele exibe um ícone e, quando selecionado, anima a exibição do título.

import 'package:flutter/material.dart';
import 'package:runit/core/theme/app_colors.dart';

// Um item de navegação animado.
class AnimatedNavItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool isSelected;
  final Color selectedColor;
  final VoidCallback onTap;

  const AnimatedNavItem({
    super.key,
    required this.icon,
    required this.title,
    required this.isSelected,
    required this.selectedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
        decoration: BoxDecoration(
          color: isSelected ? selectedColor.withOpacity(0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 24,
              color: isSelected ? selectedColor : AppColors.grey,
            ),
            // Anima a largura do widget para exibir ou ocultar o texto.
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              child: isSelected ? _buildSelectedText() : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  // Widget extraído para o texto quando o item está selecionado.
  Widget _buildSelectedText() {
    return Padding(
      padding: const EdgeInsets.only(left: 5.0),
      child: Text(
        title,
        style: TextStyle(
          color: selectedColor,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}