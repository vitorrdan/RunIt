import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:runit/core/theme/app_theme.dart';

class ThemeNotifier extends ChangeNotifier {
  // Chave para salvar no SharedPreferences
  static const String _themeKey = "theme_is_dark";

  late SharedPreferences _prefs;
  bool _isDarkMode = false;

  // Getter público para o app saber o estado atual
  bool get isDarkMode => _isDarkMode;

  // Getter para o MaterialApp usar o tema correto
  // *** IMPORTANTE: Estou assumindo que seu `app_theme.dart`
  // *** tem uma classe AppTheme com `static ThemeData lightTheme`
  // *** e `static ThemeData darkTheme`. Se os nomes forem
  // *** diferentes, ajuste abaixo.
  ThemeData get currentTheme =>
      _isDarkMode ? AppTheme.darkTheme : AppTheme.lightTheme;

  ThemeMode get currentThemeMode =>
      _isDarkMode ? ThemeMode.dark : ThemeMode.light;

  // Construtor: Carrega o tema salvo assim que o app inicia
  ThemeNotifier() {
    _loadTheme();
  }

  // Método privado para carregar a preferência
  Future<void> _loadTheme() async {
    _prefs = await SharedPreferences.getInstance();
    // Lê o valor. Se for nulo (primeira vez), usa 'false' (claro)
    _isDarkMode = _prefs.getBool(_themeKey) ?? false;
    notifyListeners(); // Avisa o app para usar o tema carregado
  }

  // Método para alternar o tema
  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    // Salva a nova preferência
    await _prefs.setBool(_themeKey, _isDarkMode);
    // Avisa todos os "ouvintes" (widgets) para se redesenharem
    notifyListeners();
  }
}
