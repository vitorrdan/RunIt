// Este arquivo define o modelo de dados para uma comunidade.
// Modelos de dados ajudam a estruturar e a tipar as informações da aplicação.

import 'package:flutter/material.dart';

// Modelo para representar uma comunidade.
class CommunityModel {
  final IconData icon; // O ícone que representa a comunidade.
  final String title; // O título da comunidade.
  final int memberCount; // Número de membros.
  final String lastMessage; // Última mensagem do chat.

  // Construtor da classe CommunityModel.
  CommunityModel({
    required this.icon,
    required this.title,
    required this.memberCount,
    required this.lastMessage,
  });
}