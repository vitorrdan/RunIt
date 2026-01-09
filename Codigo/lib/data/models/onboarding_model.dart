// Este arquivo define o modelo de dados para as telas de onboarding.
// Ele estrutura o conteúdo de cada página de introdução da aplicação.

class OnboardingModel {
  final String title; // O título da página.
  final String description; // A descrição da página.
  final String imagePath; // O caminho para a imagem da página.

  // Construtor da classe OnboardingModel.
  OnboardingModel({
    required this.title,
    required this.description,
    required this.imagePath,
  });
}