import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:runit/core/theme/notifier.dart';
import 'package:runit/data/models/run_stats.dart';
import 'package:runit/data/models/user_model.dart';
import 'package:runit/data/repositories/sqlite/run_repository.dart';
import 'package:runit/data/repositories/firebase/user_repository.dart';
import 'package:runit/presentation/screens/auth/initial_options_screen.dart';
import 'package:runit/presentation/screens/profile/edit_profile_screen.dart';
import 'package:runit/presentation/screens/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _userRepo = UserRepository();
  final _runRepo = RunRepository();
  String? _userId;
  Future<UserModel?>? _futureUser;
  Future<RunStats>? _futureStats;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString('current_user_uid');
    setState(() {
      _userId = uid;
      _futureUser = uid != null ? _userRepo.getUserById(uid) : Future.value(null);
      _futureStats = uid != null ? _getRunStatsForUser(uid) : Future.value(RunStats.empty());
    });
  }

  Future<RunStats> _getRunStatsForUser(String userId) async {
    final runs = await _runRepo.getRunsByUser(userId);
    final count = runs.length;
    final totalDistM = runs.fold<double>(0.0, (a, r) => a + r.distanceMeters);
    final totalSecs = runs.fold<int>(0, (a, r) => a + r.durationSeconds);
    return RunStats(
      runsCount: count,
      totalDistanceKm: totalDistM / 1000.0,
      totalDuration: Duration(seconds: totalSecs),
    );
  }

  String _formatTotalDurationShort(Duration d) {
    if (d.inHours >= 1) return '${d.inHours}h';
    final m = d.inMinutes;
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu Perfil'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EditProfileScreen()),
              );
              if (mounted) _load();
            },
          ),
          Consumer<ThemeNotifier>(
            builder: (context, themeNotifier, child) {
              return IconButton(
                icon: Icon(
                  themeNotifier.isDarkMode
                      ? Icons.wb_sunny
                      : Icons.nightlight_round,
                ),
                onPressed: () {
                  Provider.of<ThemeNotifier>(context, listen: false)
                      .toggleTheme();
                },
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          FutureBuilder<UserModel?>(
            future: _futureUser,
            builder: (context, snap) {
              final u = snap.data;
              return Column(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: theme.scaffoldBackgroundColor,
                    backgroundImage: (u?.avatarBase64 != null)
                        ? MemoryImage(base64Decode(u!.avatarBase64!))
                        : null,
                    child: (u?.avatarBase64 == null)
                        ? Icon(Icons.person, size: 48, color: theme.hintColor)
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    u?.name ?? 'Usuário',
                    style: theme.textTheme.headlineSmall,
                  ),
                  Text(
                    u?.email ?? '',
                    style: theme.textTheme.bodyLarge,
                  ),
                  if ((u?.location ?? '').isNotEmpty)
                    Text(
                      u!.location!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.hintColor
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          FutureBuilder<RunStats>(
            future: _futureStats,
            builder: (context, snap) {
              final s = snap.data ?? RunStats.empty();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _StatCard(value: s.totalDistanceKm.toStringAsFixed(1), label: 'Total KM'),
                  _StatCard(value: (s.runsCount).toString(), label: 'Corridas'),
                  _StatCard(value: _formatTotalDurationShort(s.totalDuration), label: 'Tempo Total'),
                ],
              );
            },
          ),
          const _GamificationSection(),
          const SizedBox(height: 24),
          FutureBuilder<UserModel?>(
            future: _futureUser,
            builder: (context, snap) {
              final bio = (snap.data?.bio ?? '').trim();
              return _InfoSection(
                icon: Icons.info_outline,
                title: 'Sobre Mim',
                content: bio.isEmpty ? 'Sem descrição no momento.' : bio,
              );
            },
          ),
          const SizedBox(height: 24),
          _OptionsList(onOpenSettings: () {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
          }, onLogout: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove('current_user_uid');
            if (!mounted) return;
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const InitialOptionsScreen()),
                  (route) => false,
            );
          }),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold
            )
        ),
        Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.hintColor
            )
        ),
      ],
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.icon, required this.title, required this.content});
  final IconData icon;
  final String title;
  final String content;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      color: theme.cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        leading: Icon(icon, color: theme.colorScheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0, bottom: 4.0),
          child: Text(content),
        ),
      ),
    );
  }
}

class _OptionsList extends StatelessWidget {
  const _OptionsList({required this.onOpenSettings, required this.onLogout});
  final VoidCallback onOpenSettings;
  final VoidCallback onLogout;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        _OptionTile(icon: Icons.settings_outlined, title: 'Configurações', onTap: onOpenSettings),
        const _OptionTile(icon: Icons.help_outline, title: 'Ajuda e Suporte'),
        _OptionTile(
            icon: Icons.logout,
            title: 'Sair',
            color: theme.colorScheme.error,
            onTap: onLogout
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.icon, required this.title, this.onTap, this.color});
  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color effectiveColor = color ?? theme.textTheme.bodyLarge!.color!;

    return Card(
      elevation: 0,
      color: theme.cardColor,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        leading: Icon(icon, color: effectiveColor),
        title: Text(title, style: TextStyle(color: effectiveColor)),
        trailing: Icon(Icons.arrow_forward_ios, size: 16, color: theme.hintColor),
        onTap: onTap,
      ),
    );
  }
}

// Streak + Conquistas
class _GamificationSection extends StatelessWidget {
  const _GamificationSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const Color primaryOrange = Color(0xFFF77F47); // Assumindo o laranja primário

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 0.0, vertical: 22.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- SEÇÃO STREAK ---
          Row(
            children: [
              Icon(Icons.local_fire_department, color: primaryOrange, size: 20),
              const SizedBox(width: 8),
              Text(
                'Streak',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Nível e Barra de Progresso (PLACEHOLDER ESTÁTICO)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: primaryOrange, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Nível e Dias
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Nível 5',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: primaryOrange),
                    ),
                    Text(
                      '5 dias', // Placeholder para dias de streak
                      style: theme.textTheme.titleMedium?.copyWith(color: theme.hintColor),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                
                // Barra de Progresso 
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: 0.25, // 25% estático
                    backgroundColor: theme.hintColor.withOpacity(0.3),
                    valueColor: const AlwaysStoppedAnimation<Color>(primaryOrange),
                    minHeight: 10,
                  ),
                ),
                const SizedBox(height: 4),
                // Texto de Progresso
                Text(
                  '75% para o Nível 6', // Placeholder de texto
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),

        // SEÇÃO MINHAS CONQUISTAS
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 1. ÍCONE DE MEDALHA (Militar) + TÍTULO
              Row(
                children: [
                  const Icon(Icons.military_tech, color: primaryOrange, size: 20), // Ícone na cor Laranja
                  const SizedBox(width: 8),
                  Text(
                    'Minhas Conquistas',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              
              // 2. MEDALHAS 
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: theme.cardColor, // Fundo branco/cinza claro do seu Card
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.military_tech, color: Color(0xFFFFD700), size: 30), 
                    const SizedBox(width: 4),
                    
                    const Icon(Icons.military_tech, color: Color(0xFFC0C0C0), size: 30), 
                    const SizedBox(width: 4),
                    Icon(Icons.arrow_forward_ios, size: 16, color: theme.hintColor),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

