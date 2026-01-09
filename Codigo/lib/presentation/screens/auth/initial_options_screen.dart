// Este arquivo implementa a tela inicial de autenticação,
// onde o usuário pode escolher entre entrar ou se cadastrar no aplicativo.

import 'package:flutter/material.dart';
import 'package:runit/core/navigation/app_router.dart';
import 'package:runit/presentation/screens/auth/login_screen.dart';
import 'package:runit/presentation/screens/auth/registration_screen.dart';

// A tela de opções iniciais, onde o usuário escolhe entre login e cadastro.
class InitialOptionsScreen extends StatefulWidget {
  const InitialOptionsScreen({super.key});

  @override
  State<InitialOptionsScreen> createState() => _InitialOptionsScreenState();
}

class _InitialOptionsScreenState extends State<InitialOptionsScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    // Controlador de animação para as transições.
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    // Animação de fade (esmaecimento).
    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

    // Animação de slide (deslizamento).
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    // Inicia as animações.
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildAnimatedLogo(),
              const SizedBox(height: 100),
              // Botão para navegar para a tela de login.
              _buildAnimatedButton(
                text: 'ENTRAR',
                onPressed: () => Navigator.of(context).push(AppRouter.createFadeRoute(const LoginScreen())),
                isElevated: true,
              ),
              const SizedBox(height: 20),
              // Botão para navegar para a tela de cadastro.
              _buildAnimatedButton(
                text: 'CADASTRAR',
                onPressed: () => Navigator.of(context).push(AppRouter.createFadeRoute(const RegistrationScreen())),
                isElevated: false,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Widget extraído para o logo animado.
  Widget _buildAnimatedLogo() {
    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Image.asset('assets/images/logoEscrita.png', width: 180),
      ),
    );
  }

  // Widget extraído e reutilizável para os botões animados.
  Widget _buildAnimatedButton({
    required String text,
    required VoidCallback onPressed,
    required bool isElevated,
  }) {
    final button = isElevated
        ? ElevatedButton(onPressed: onPressed, child: Text(text))
        : TextButton(
      onPressed: onPressed,
      child: Text(
        text,
        style: const TextStyle(decoration: TextDecoration.underline),
      ),
    );

    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: SizedBox(width: double.infinity, child: button),
      ),
    );
  }
}