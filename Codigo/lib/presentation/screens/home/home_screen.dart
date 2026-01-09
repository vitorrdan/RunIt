import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:math';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/presentation/screens/goals/goals_screen.dart';
import 'package:runit/presentation/screens/notification/notification_screen.dart';
//import 'package:runit/data/repositories/sqlite/run_repository.dart';
import 'package:runit/data/models/run_model.dart';
import 'package:runit/data/models/conquered_area_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:runit/data/models/goal_model.dart';
import 'package:runit/data/repositories/sqlite/goal_repository.dart';
import '../../../data/repositories/sqlite/run_repository.dart';
import '../../../domain/usecases/get_run_metrics.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}


class _HomeScreenState extends State<HomeScreen> {
  final GoalRepository _goalRepo = GoalRepository.instance;
  final RunRepository _runRepo = RunRepository();

  List<Goal> _goals = [];


  // Variáveis para o gráfico
  List<Map<String, dynamic>> _weeklyData = [];
  double _maxWeeklyDistance = 10.0;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    await _loadGoals();
    await _loadWeeklyStats();
  }

  Future<void> _loadGoals() async {
    final goalsFromDb = await _goalRepo.getGoals();
    if (mounted) {
      setState(() {
        _goals = goalsFromDb;
      });
    }
  }

  // --- LÓGICA DO GRÁFICO SEMANAL ---
  Future<void> _loadWeeklyStats() async {
    final prefs = await SharedPreferences.getInstance();

    final uid = prefs.getString('current_user_uid');

    if (uid == null) {
      if (mounted) {
        setState(() {
          _weeklyData = [];
          _maxWeeklyDistance = 10.0;
        });
      }
      return;
    }
    final allRuns = await _runRepo.getRunsByUser(uid);

    final now = DateTime.now();
    // Normaliza para o início do dia (00:00:00)
    final today = DateTime(now.year, now.month, now.day);

    // Encontra a Segunda-feira da semana atual (Dia 1 = Segunda)
    final currentWeekStart = today.subtract(Duration(days: now.weekday - 1));

    List<Map<String, dynamic>> tempData = [];
    double maxDist = 0.0;

    // Loop para as últimas 8 semanas (0 = atual, 7 = mais antiga)
    for (int i = 7; i >= 0; i--) {
      // Data de início da semana (Segunda-feira)
      final startOfWeek = currentWeekStart.subtract(Duration(days: i * 7));
      // Data de fim da semana (Domingo 23:59:59)
      final endOfWeek = startOfWeek.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));

      double weeklySumMeters = 0.0;

      for (var run in allRuns) {
        if (run.endTime.isAfter(startOfWeek) && run.endTime.isBefore(endOfWeek)) {
          weeklySumMeters += run.distanceMeters;
        }
      }

      double weeklySumKm = weeklySumMeters / 1000.0;

      if (weeklySumKm > maxDist) maxDist = weeklySumKm;

      String label = "${startOfWeek.day.toString().padLeft(2, '0')}/${startOfWeek.month.toString().padLeft(2, '0')}";

      tempData.add({
        'label': label,
        'value': double.parse(weeklySumKm.toStringAsFixed(1)),
      });
    }

    if (maxDist == 0) maxDist = 10.0;
    else maxDist = maxDist * 1.2;

    if (mounted) {
      setState(() {
        _weeklyData = tempData;
        _maxWeeklyDistance = maxDist;
      });
    }
  }

  // --- FUNÇÃO DE TESTE PARA INSERIR DADOS ---
  Future<void> _inserirDadosFicticiosNoBanco() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = prefs.getString('current_user_uid');

      if (uid == null) return;

      final agora = DateTime.now();

      List<RunModel> corridasFake = [
        RunModel(
          startTime: agora.subtract(const Duration(hours: 1)),
          endTime: agora,
          durationSeconds: 1800,
          distanceMeters: 5500,
          averageSpeedKmh: 11.0,
          userId: uid,
        ),
        RunModel(
          startTime: agora.subtract(const Duration(days: 8, hours: 1)),
          endTime: agora.subtract(const Duration(days: 8)),
          durationSeconds: 3600,
          distanceMeters: 12000,
          averageSpeedKmh: 12.0,
          userId: uid,
        ),
        RunModel(
          startTime: agora.subtract(const Duration(days: 22, hours: 1)),
          endTime: agora.subtract(const Duration(days: 22)),
          durationSeconds: 2500,
          distanceMeters: 8200,
          averageSpeedKmh: 10.5,
          userId: uid,
        ),
      ];

      for (var run in corridasFake) {
        await _runRepo.insertRunWithDetails(
          run: run,
          points: [],
          areas: [],
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dados inseridos com sucesso!')),
        );
      }
      await _loadAllData();
    } catch (e) {
      debugPrint("ERRO: $e");
    }
  }

  void _navigateToGoals(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GoalsScreen(goals: _goals),
      ),
    );
    _loadGoals();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu Desempenho'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () {},
        ),
        actions: [
          // BOTÃO DE TESTE (Remover depois)
          IconButton(
            icon: const Icon(Icons.add_chart, color: Colors.red),
            tooltip: "Inserir Dados Fake",
            onPressed: _inserirDadosFicticiosNoBanco,
          ),
          IconButton(
            icon: const Icon(Icons.notifications_none_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const NotificationScreen(),
                ),
              );
            },
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _StatsRow(),
            const SizedBox(height: 16),

            if (_goals.isEmpty)
              _EmptyGoalCard(
                onTap: () {
                  _navigateToGoals(context);
                },
              )
            else
              InkWell(
                onTap: () {
                  _navigateToGoals(context);
                },
                borderRadius: BorderRadius.circular(15.0),
                child: _GoalCard(
                  goal: _goals.first,
                ),
              ),

            const SizedBox(height: 24),
            _HistorySection(),
            const SizedBox(height: 24),

            // CHAMADA DO GRÁFICO
            _WeeklyChart(
              data: _weeklyData,
              maxDistance: _maxWeeklyDistance,
            ),
          ],
        ),
      ),
    );
  }
}

// Widget para a linha de estatísticas (Distância e Ritmo).
// lib/presentation/screens/home/home_screen.dart (Substitua a CLASSE _StatsRow)

// Widget para a linha de estatísticas (Distância e Ritmo) - AGORA DINÂMICO
// --- WIDGETS AUXILIARES ---

class _StatsRow extends StatelessWidget {
  const _StatsRow();

  Future<RunMetrics> _loadMetrics() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString('current_user_uid');

    if (uid == null) {
      return RunMetrics(totalDistanceKm: 0.0, avgPace: '0:00 min/km');
    }

    final runRepository = RunRepository();
    final runs = await runRepository.getRunsByUser(uid);

    if (runs.isEmpty) {
      return RunMetrics(totalDistanceKm: 0.0, avgPace: '0:00 min/km');
    }

    final totalDistanceMeters =
    runs.fold<double>(0.0, (sum, run) => sum + run.distanceMeters);
    final totalDistanceKm = totalDistanceMeters / 1000.0;

    final totalDurationInSeconds =
    runs.fold<int>(0, (sum, run) => sum + run.durationSeconds);

    if (totalDistanceKm == 0) {
      return RunMetrics(totalDistanceKm: 0.0, avgPace: '0:00 min/km');
    }

    final totalMinutes = totalDurationInSeconds / 60.0;
    final pace = totalMinutes / totalDistanceKm;

    final minutes = pace.floor();
    final seconds = ((pace - minutes) * 60).round();

    final avgPace = '$minutes:${seconds.toString().padLeft(2, '0')} min/km';

    return RunMetrics(totalDistanceKm: totalDistanceKm, avgPace: avgPace);
  }

  @override
  Widget build(BuildContext context) {

    return FutureBuilder<RunMetrics>(
      future: _loadMetrics(),
      builder: (context, snapshot) {

        // Estado de Carregamento (Corrigido com os ícones)
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: Icons.directions_run, // Ícone da Distância
                  label: 'Carregando...',
                  value: '...'
                )
              ),
              SizedBox(width: 16),
              Expanded(
                child: _StatCard(
                  icon: Icons.timer_outlined, // Ícone do Ritmo
                  label: 'Carregando...',
                  value: '...'
                )
              ),
            ],
          );
        }

        // Se houver erro ou dados vazios, usamos 0.0 e 0:00 como fallback
        final metrics = snapshot.data ?? RunMetrics(totalDistanceKm: 0.0, avgPace: '0:00 min/km');

        // 3. Exibição dos Dados Dinâmicos
        return Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.directions_run, // Ícone da Distância
                label: 'Distancia Total',
                // Usa o dado real calculado
                value: '${metrics.totalDistanceKm.toStringAsFixed(1)} km',
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _StatCard(
                icon: Icons.timer_outlined, // Ícone do Ritmo
                label: 'Ritmo Médio',
                // Usa o dado real calculado
                value: metrics.avgPace,
              ),
            ),
          ],
        );
      },
    );
  }
}


// Widget para um card de estatística individual.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primaryOrange, size: 28),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: AppColors.grey, fontSize: 14)),
          Text(value, style: const TextStyle(color: AppColors.darkBlue, fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal});
  final Goal goal;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              goal.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.darkBlue),
            ),
            Text(
              goal.subtitle,
              style: const TextStyle(fontSize: 14, color: AppColors.grey),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: goal.progressDecimal,
                      backgroundColor: AppColors.lightBackground,
                      color: AppColors.primaryOrange,
                      minHeight: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  goal.progressPercentage,
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.darkBlue, fontSize: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyGoalCard extends StatelessWidget {
  final VoidCallback onTap;
  const _EmptyGoalCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15.0),
      child: Card(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        color: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: Container(
          padding: const EdgeInsets.all(16.0),
          height: 100,
          child: const Center(
            child: Text(
              'Definir novas metas',
              style: TextStyle(fontSize: 16, color: AppColors.grey, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}

// --- SEÇÃO DE HISTÓRICO ---
class _HistorySection extends StatefulWidget {
  @override
  State<_HistorySection> createState() => _HistorySectionState();
}

class _HistorySectionState extends State<_HistorySection> {
  final _repo = RunRepository();
  Future<List<RunModel>>? _futureRuns; // Mantém a declaração

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString('current_user_uid');

    if (uid == null) {
      setState(() => _futureRuns = Future.value(<RunModel>[]));
      return;
    }

    try {
      final runs = await _repo.getRunsByUser(uid, limit: 20);
      setState(() {
        _futureRuns = Future.value(runs);
      });
    } catch (e) {
      print('Erro ao carregar histórico: $e');
      setState(() {
        _futureRuns = Future.value(<RunModel>[]);
      });
    }
  }

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  String _fmtTime(Duration dur) {
    String two(int n) => n.toString().padLeft(2, '0');
    if (dur.inHours >= 1) return '${two(dur.inHours)}:${two(dur.inMinutes.remainder(60))}';
    return '${two(dur.inMinutes)}:${two(dur.inSeconds.remainder(60))}';
  }

  void _openRunDetails(BuildContext context, RunModel run) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) {
        final runId = run.id;
        return FutureBuilder<List<ConqueredAreaModel>>(
          future: runId == null
              ? Future.value(const <ConqueredAreaModel>[])
              : _repo.getConqueredAreasByRunId(runId),
          builder: (context, snap) {
            final areas = snap.data ?? const <ConqueredAreaModel>[];
            // Cálculos
            final totalAreaM2 = areas.fold<double>(0.0, (a, e) => a + e.areaM2);
            const perMeterPoints = 0.02;
            const perSquareMeterPoints = 0.002;
            final ptsDist = (run.distanceMeters * perMeterPoints).round();
            final ptsArea = (totalAreaM2 * perSquareMeterPoints).round();
            final savedPoints = run.points;
            int territoryPts =
                savedPoints > 0 ? (savedPoints - (ptsDist + ptsArea)) : 0;
            if (territoryPts < 0) territoryPts = 0;
            final totalPts = savedPoints > 0 ? savedPoints : ptsDist + ptsArea;
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F2FF),
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.calendar_today,
                            size: 18, color: AppColors.primaryOrange),
                        const SizedBox(width: 6),
                        Text(_fmtDate(run.endTime),
                            style:
                            const TextStyle(fontWeight: FontWeight.bold)),
                        const Spacer(),
                        const Icon(Icons.access_time,
                            size: 18, color: AppColors.primaryOrange),
                        const SizedBox(width: 6),
                        Text(
                            _fmtTime(
                                Duration(seconds: run.durationSeconds)),
                            style:
                            const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if ((run.screenshotPath ?? '').isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 260),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(run.screenshotPath!),
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    // Nota: Certifique-se de que a classe _IconDetailRow exista no seu código
                    // Se não existir, substitua por Rows normais ou crie o widget.
                    _IconDetailRow(
                        icon: Icons.directions_run,
                        label: 'Distância',
                        value:
                        '${(run.distanceMeters / 1000).toStringAsFixed(2)} km'),
                    _IconDetailRow(
                        icon: Icons.speed,
                        label: 'Velocidade média',
                        value:
                        '${run.averageSpeedKmh.toStringAsFixed(1)} km/h'),
                    _IconDetailRow(
                        icon: Icons.map_outlined,
                        label: 'Área conquistada',
                        value:
                        '${(totalAreaM2 / 1e6).toStringAsFixed(4)} km²'),
                    _IconDetailRow(
                        icon: Icons.star_border,
                        label: 'Pontos por distância',
                        value: '+$ptsDist'),
                    _IconDetailRow(
                        icon: Icons.star_border,
                        label: 'Pontos por área',
                        value: '+$ptsArea'),
                    const Divider(height: 18),
                    Row(
                      children: [
                        const Icon(Icons.emoji_events_outlined,
                            color: AppColors.primaryOrange),
                        const SizedBox(width: 8),
                        const Expanded(child: Text('Total de pontos:')),
                        Text('$totalPts',
                            style:
                            const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ); // <--- AQUI FALTAVA O FECHAMENTO DO FUTUREBUILDER
      },
    );
  }
  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                'Histórico de Corridas',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.darkBlue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 110,
              child: FutureBuilder<List<RunModel>>(
                future: _futureRuns,
                builder: (context, snap) {
                  final runs = snap.data ?? const <RunModel>[];
                  if (runs.isEmpty) {
                    return const Center(child: Text('Nenhuma corrida encontrada.'));
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    scrollDirection: Axis.horizontal,
                    itemCount: runs.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, i) {
                      final r = runs[i];
                      return GestureDetector(
                        onTap: () => _openRunDetails(context, r),
                        child: _RunHistoryCard(
                          date: _fmtDate(r.endTime),
                          time: _fmtTime(Duration(seconds: r.durationSeconds)),
                          distance: '${(r.distanceMeters / 1000).toStringAsFixed(1)} Km',
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconDetailRow extends StatelessWidget {
  const _IconDetailRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primaryOrange),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.darkBlue))),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.darkBlue)),
        ],
      ),
    );
  }
}

class _RunHistoryCard extends StatelessWidget {
  const _RunHistoryCard({required this.date, required this.time, required this.distance});
  final String date;
  final String time;
  final String distance;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5F5),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_today, size: 16, color: AppColors.primaryOrange),
              const SizedBox(width: 8),
              Text(date, style: const TextStyle(color: AppColors.darkBlue, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          Text(distance, style: const TextStyle(color: AppColors.darkBlue, fontWeight: FontWeight.bold, fontSize: 19)),
          Text(time, style: const TextStyle(color: AppColors.grey, fontSize: 12)),
        ],
      ),
    );
  }
}

// --- GRÁFICO SEMANAL (CLASSE CORRIGIDA) ---
class _WeeklyChart extends StatelessWidget {
  // Alteração: Agora aceita a lista de dados dinâmicos e o máximo
  final List<Map<String, dynamic>> data;
  final double maxDistance;

  const _WeeklyChart({
    super.key,
    this.data = const [],
    this.maxDistance = 14.0,
  });

  @override
  Widget build(BuildContext context) {
    final chartData = data.isEmpty
        ? List.generate(8, (i) => {'label': '--', 'value': 0.0})
        : data;

    return Card(
      elevation: 0,
      color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Distancia semanal',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppColors.darkBlue,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: chartData.map((entry) {
                  return _Bar(
                    label: entry['label'] as String,
                    value: (entry['value'] as num).toDouble(),
                    maxValue: maxDistance,
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.label, required this.value, required this.maxValue});

  final String label;
  final double value;
  final double maxValue;

  @override
  Widget build(BuildContext context) {
    final safeMax = maxValue == 0 ? 1.0 : maxValue;
    double barHeight = (value / safeMax) * 110;
    if (barHeight > 110) barHeight = 110;
    if (barHeight < 0) barHeight = 0;

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          value > 0 ? '${value.toInt()}km' : '',
          style: const TextStyle(fontSize: 10, color: AppColors.grey, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 2),
        Container(
          height: barHeight,
          width: 12,
          decoration: BoxDecoration(
            color: value > 0 ? AppColors.darkBlue : Colors.grey.withOpacity(0.3),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.grey),
        ),
      ],
    );
  }
}