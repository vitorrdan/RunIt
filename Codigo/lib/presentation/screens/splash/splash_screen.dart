// Este arquivo implementa a tela de splash, que é exibida rapidamente
// quando o aplicativo é iniciado, geralmente para carregar recursos iniciais.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:runit/core/navigation/app_router.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/presentation/screens/auth/initial_options_screen.dart';

// A tela de splash.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isVisible = true;

  @override
  void initState() {
    super.initState();
    _initSplash();
  }

  // Inicializa a tela de splash.
  void _initSplash() {
    // Esconde as barras de sistema.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);

    // Timer para iniciar a animação de fade-out.
    Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _isVisible = false);
      }
    });

    // Timer para navegar para a próxima tela após a animação.
    Timer(const Duration(milliseconds: 3500), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          AppRouter.createFadeRoute(const InitialOptionsScreen()),
        );
      }
    });
  }

  @override
  void dispose() {
    // Restaura a UI do sistema ao sair da tela.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      body: AnimatedOpacity(
        opacity: _isVisible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 500),
        child: Center(
          child: Image.asset(
            'assets/images/logo_loading.gif',
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}