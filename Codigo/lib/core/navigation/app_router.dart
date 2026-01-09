// Este arquivo define rotas de navegação personalizadas para a aplicação.
// Centralizar a lógica de navegação ajuda a manter o código organizado e reutilizável.

import 'package:flutter/material.dart';

// A classe AppRouter centraliza a lógica de navegação customizada.
class AppRouter {
  // Cria uma rota com uma transição de fade (esmaecimento).
  static Route<dynamic> createFadeRoute(Widget page) {
    return PageRouteBuilder(
      // Constrói a página de destino da rota.
      pageBuilder: (context, animation, secondaryAnimation) => page,
      // Constrói as transições da rota.
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        // Usa um FadeTransition para a animação de entrada/saída da página.
        return FadeTransition(
          opacity: animation,
          child: child,
        );
      },
    );
  }
}