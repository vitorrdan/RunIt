// Este arquivo centraliza a configuração do tema da aplicação,
// definindo estilos para widgets como AppBar, botões e campos de texto.

import 'package:flutter/material.dart';
import 'package:runit/core/theme/app_colors.dart';

// A classe AppTheme centraliza a configuração do tema da aplicação.
class AppTheme {

  // Getter estático para o tema claro da aplicação.
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: AppColors.primaryOrange, // Cor primária do tema.
      scaffoldBackgroundColor: AppColors.lightBackground, // Cor de fundo padrão para os Scaffolds.
      fontFamily: 'Roboto', // Fonte padrão da aplicação.

      // Esquema de cores principal
      colorScheme: const ColorScheme.light(
        primary: AppColors.primaryOrange,
        secondary: AppColors.primaryOrange, // <-- CORRIGIDO
        background: AppColors.lightBackground,
        surface: AppColors.white, // Cor de Cards
        onPrimary: AppColors.white,
        onSecondary: AppColors.white,
        onBackground: AppColors.darkBlue,
        onSurface: AppColors.darkBlue, // Texto em Cards
        error: AppColors.accentRed,
        onError: AppColors.white,
      ),

      // Tema para a AppBar.
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightBackground,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.darkBlue),
        titleTextStyle: TextStyle(
          color: AppColors.darkBlue,
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      ),
      // Tema para os TextButtons.
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.darkBlue,
        ),
      ),
      // Tema para os ElevatedButtons.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryOrange,
          foregroundColor: AppColors.white,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          padding: const EdgeInsets.symmetric(vertical: 15),
        ),
      ),
      // Tema para a decoração dos campos de texto (InputDecoration).
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      cardColor: AppColors.white,
      hintColor: AppColors.grey,
    );
  }

  // --- NOVO TEMA ESCURO ---
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: AppColors.primaryOrange,
      scaffoldBackgroundColor: AppColors.darkBlue, // Fundo escuro
      fontFamily: 'Roboto',

      // Esquema de cores principal para o modo escuro
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primaryOrange,
        secondary: AppColors.primaryOrange, // <-- CORRIGIDO
        background: AppColors.darkBlue,
        surface: Color(0xFF2c3e50), // Cor de Card (cinza-azulado escuro)
        onPrimary: AppColors.white,
        onSecondary: AppColors.white,
        onBackground: AppColors.white, // Texto no Scaffold
        onSurface: AppColors.white, // Texto em Cards
        error: AppColors.accentRed,
        onError: AppColors.white,
      ),

      // Tema para a AppBar (escura)
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBlue,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.white), // Ícones brancos
        titleTextStyle: TextStyle(
          color: AppColors.white, // Título branco
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      ),
      // Tema para os TextButtons (escuro)
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.white, // Texto branco
        ),
      ),
      // Tema para os ElevatedButtons (funciona bem no escuro)
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryOrange,
          foregroundColor: AppColors.white,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          padding: const EdgeInsets.symmetric(vertical: 15),
        ),
      ),
      // Tema para os campos de texto (escuro)
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        fillColor: Colors.white.withOpacity(0.1), // Fundo sutil para o campo
        filled: true,
      ),
      cardColor: const Color(0xFF2c3e50), // Cor de Card
      hintColor: AppColors.grey,
    );
  }
}

