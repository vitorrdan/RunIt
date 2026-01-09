// Arquivo: presentation/screens/settings/settings_screen.dart
// Descrição: Tela simples de configurações com cards de navegação.

import 'package:flutter/material.dart';
import 'package:runit/core/theme/app_colors.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _SettingsCard(
            title: 'Notificações',
            subtitle: 'Ativar lembretes de corrida e metas',
            leading: Icons.notifications_none,
          ),
          SizedBox(height: 8),
          _SettingsCard(
            title: 'Unidades',
            subtitle: 'Distância em quilômetros (km)',
            leading: Icons.straighten,
          ),
          SizedBox(height: 8),
          _SettingsCard(
            title: 'Privacidade',
            subtitle: 'Gerenciar permissões e dados',
            leading: Icons.privacy_tip_outlined,
          ),
          SizedBox(height: 8),
          _SettingsCard(
            title: 'Sobre',
            subtitle: 'Versão do app e créditos',
            leading: Icons.info_outline,
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.title,
    required this.subtitle,
    required this.leading,
  });

  final String title;
  final String subtitle;
  final IconData leading;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Icon(leading, color: AppColors.darkBlue),
        title: Text(title, style: const TextStyle(color: AppColors.darkBlue)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () {},
      ),
    );
  }
}

