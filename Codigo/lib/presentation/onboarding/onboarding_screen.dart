// Este arquivo implementa a tela de onboarding, que é a primeira experiência do usuário com o aplicativo.
// Ele usa um PageView para exibir uma série de telas introdutórias.

import 'package:flutter/material.dart';
import 'package:runit/data/models/onboarding_model.dart';
import 'package:runit/presentation/screens/auth/initial_options_screen.dart';
import 'package:runit/presentation/widgets/onboarding_page_widget.dart';

// A tela de Onboarding, que guia o usuário pela primeira vez no app.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Lista com os dados de cada página do onboarding.
  final List<OnboardingModel> _onboardingData = [
    OnboardingModel(
      title: 'Bem-vindo ao Run It!',
      description: 'A sua nova comunidade de corrida. Conecte-se com amigos, participe de grupos e supere seus limites.',
      imagePath: 'assets/images/onboarding1.svg',
    ),
    OnboardingModel(
      title: 'Acompanhe seu Progresso',
      description: 'Monitore suas corridas, analise suas estatísticas e veja sua evolução ao longo do tempo.',
      imagePath: 'assets/images/onboarding2.svg',
    ),
    OnboardingModel(
      title: 'Alcance o Topo do Ranking',
      description: 'Compare seu desempenho com o de outros corredores e dispute pela primeira posição.',
      imagePath: 'assets/images/onboarding3.svg',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // O PageView permite a navegação entre as páginas de onboarding.
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _onboardingData.length,
                onPageChanged: (int page) {
                  setState(() {
                    _currentPage = page;
                  });
                },
                itemBuilder: (context, index) {
                  return OnboardingPageWidget(
                    model: _onboardingData[index],
                  );
                },
              ),
            ),
            _buildPageIndicator(), // O indicador de página atual.
            _buildNavigationButtons(), // Os botões de navegação (voltar/avançar).
          ],
        ),
      ),
    );
  }

  // Constrói o indicador de página.
  Widget _buildPageIndicator() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_onboardingData.length, (index) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.symmetric(horizontal: 4.0),
          height: 8.0,
          width: _currentPage == index ? 24.0 : 8.0,
          decoration: BoxDecoration(
            color: _currentPage == index ? Theme.of(context).primaryColor : Colors.grey,
            borderRadius: BorderRadius.circular(4.0),
          ),
        );
      }),
    );
  }

  // Constrói os botões de navegação.
  Widget _buildNavigationButtons() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Botão de voltar, visível apenas a partir da segunda página.
          _currentPage != 0
              ? TextButton(
            onPressed: () {
              _pageController.previousPage(
                duration: const Duration(milliseconds: 500),
                curve: Curves.ease,
              );
            },
            child: const Text('VOLTAR'),
          )
              : const SizedBox(),
          // Botão de "Começar" na última página.
          _currentPage == _onboardingData.length - 1
              ? ElevatedButton(
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (context) => const InitialOptionsScreen()),
              );
            },
            child: const Text('COMEÇAR'),
          )
          // Botão de "Avançar" nas outras páginas.
              : ElevatedButton(
            onPressed: () {
              _pageController.nextPage(
                duration: const Duration(milliseconds: 500),
                curve: Curves.ease,
              );
            },
            child: const Text('AVANÇAR'),
          ),
        ],
      ),
    );
  }
}