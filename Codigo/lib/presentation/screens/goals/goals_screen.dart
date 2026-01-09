// lib/presentation/screens/goals/goals_screen.dart

import 'package:flutter/material.dart';
import 'package:runit/data/repositories/sqlite/goal_repository.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/data/models/goal_model.dart';
import 'package:flutter/services.dart';

enum DuracaoUnit { hours, minutes }


class GoalsScreen extends StatefulWidget {
  final List<Goal> goals;

  const GoalsScreen({super.key, required this.goals});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  late List<Goal> _goals;
  final GoalRepository _goalRepo = GoalRepository.instance;
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _subtitleController = TextEditingController();
  final _targetValueController = TextEditingController();
  GoalType _selectedType = GoalType.distanceKm;
  // Unidade auxiliar para metas de Duração no formulário
  // Armazenamos sempre em horas no banco
  DuracaoUnit _DuracaoUnit = DuracaoUnit.hours;

  @override
  void initState() {
    super.initState();
    _goals = List.of(widget.goals);
  }

  void _undoDelete(Goal goal, int index) {
    setState(() {
      _goals.insert(index, goal);
    });
  }

  void _saveGoal({Goal? existingGoal}) async{
    if (_formKey.currentState!.validate()) {
      final String title = _titleController.text;
      final String subtitle = _subtitleController.text;
      double targetValue;
      if (_selectedType == GoalType.runsCount) {
        final i = int.tryParse(_targetValueController.text.trim());
        targetValue = (i ?? 0).toDouble();
      } else if (_selectedType == GoalType.durationH) {
        final i = int.tryParse(_targetValueController.text.trim()) ?? 0;
        targetValue = (_DuracaoUnit == DuracaoUnit.hours) ? i.toDouble() : (i / 60.0);
      } else {
        final txt = _targetValueController.text.trim().replaceAll(',', '.');
        targetValue = double.tryParse(txt) ?? 0.0;
      }

      if (existingGoal != null) {
        existingGoal.title = title;
        existingGoal.subtitle = subtitle;
        existingGoal.targetValue = targetValue;
        existingGoal.type = _selectedType;

        await _goalRepo.update(existingGoal);

        setState(() {

        });

      } else {

        final newGoal = Goal(
          title: title,
          subtitle: subtitle,
          targetValue: targetValue,
          currentValue: 0.0,
          sortOrder: _goals.length,
          type: _selectedType,
        );

        final newId = await _goalRepo.insert(newGoal);
        newGoal.id = newId;

        setState(() {
          _goals.add(newGoal);
        });
      }


      _titleController.clear();
      _subtitleController.clear();
      _targetValueController.clear();
      Navigator.of(context).pop();
    }
  }

  void _showGoalDialog({Goal? goalToEdit}) {
    if (goalToEdit != null) {
      _titleController.text = goalToEdit.title;
      _subtitleController.text = goalToEdit.subtitle;
      if (goalToEdit.type == GoalType.runsCount) {
        _targetValueController.text = goalToEdit.targetValue.toStringAsFixed(0);
      } else if (goalToEdit.type == GoalType.durationH) {
        _DuracaoUnit = DuracaoUnit.hours;
        _targetValueController.text = goalToEdit.targetValue.round().toString();
      } else {
        _targetValueController.text = goalToEdit.targetValue.toString();
      }
      _selectedType = goalToEdit.type;
    } else {
      _titleController.clear();
      _subtitleController.clear();
      _targetValueController.clear();
      _selectedType = GoalType.distanceKm;
    }

    // Define o Título do Pop-up
    final String dialogTitle =
    goalToEdit == null ? 'Nova Meta' : 'Editar Meta';

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(builder: (context, setStateDialog) {
        return AlertDialog(
          title: Text(dialogTitle),
          content: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<GoalType>(
                  value: _selectedType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tipo da meta'),
                  items: [
                    DropdownMenuItem(
                      value: GoalType.distanceKm,
                      child: Text('Distância (km)'),
                    ),
                    DropdownMenuItem(
                      value: GoalType.runsCount,
                      child: Text('Quantidade de corridas'),
                    ),
                    DropdownMenuItem(
                      value: GoalType.durationH,
                      child: Text('Duração (horas ou minutos)'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setStateDialog(() {
                        _selectedType = val;
                      });
                      if (_selectedType == GoalType.runsCount) {
                        final txt = _targetValueController.text.trim().replaceAll(',', '.');
                        final parsed = double.tryParse(txt) ?? 0.0;
                        _targetValueController.text = parsed.toInt().toString();
                      }
                    }
                  },
                ),
                if (_selectedType == GoalType.durationH) ...[
                  const SizedBox(height: 12.0),
                  DropdownButtonFormField<DuracaoUnit>(
                    value: _DuracaoUnit,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: "Unidade de duração"),
                    items: const [
                      DropdownMenuItem(value: DuracaoUnit.hours, child: Text("Horas (inteiro)")),
                      DropdownMenuItem(value: DuracaoUnit.minutes, child: Text("Minutos (inteiro)")),
                    ],
                    onChanged: (u) {
                      if (u != null) setStateDialog(() => _DuracaoUnit = u);
                    },
                  ),
                ],
                const SizedBox(height: 12.0),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Título'),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Por favor, insira um título';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16.0),
                TextFormField(
                  controller: _subtitleController,
                  decoration: const InputDecoration(labelText: 'Subtítulo'),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Por favor, insira um subtítulo';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16.0),
                TextFormField(
                  controller: _targetValueController,
                  decoration: InputDecoration(
                    labelText: _selectedType == GoalType.runsCount
                        ? 'Valor da Meta (corridas)'
                        : _selectedType == GoalType.distanceKm
                            ? 'Valor da Meta (km)'
                            : (_DuracaoUnit == DuracaoUnit.hours ? 'Valor da Meta (horas)' : 'Valor da Meta (minutos)'),
                  ),
                  keyboardType: (_selectedType == GoalType.runsCount || _selectedType == GoalType.durationH)
                      ? TextInputType.number
                      : const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: (_selectedType == GoalType.runsCount || _selectedType == GoalType.durationH)
                      ? [FilteringTextInputFormatter.digitsOnly]
                      : [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Por favor, insira um valor';
                    }
                    if (_selectedType == GoalType.runsCount) {
                      if (!RegExp(r'^\d+$').hasMatch(value)) {
                        return 'Insira um numero inteiro (ex.: 10)';
                      }
                      return null;
                    }
                    if (_selectedType == GoalType.durationH) {
                      if (!RegExp(r'^\d+$').hasMatch(value)) {
                        return 'Insira um numero inteiro';
                      }
                      return null;
                    }
                    final txt = value.replaceAll(',', '.');
                    if (double.tryParse(txt) == null) {
                      return 'Insira um numero valido';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancelar'),
              onPressed: () {
                // Apenas fecha o pop-up sem salvar
                Navigator.of(context).pop();
              },
            ),
            ElevatedButton(
              child: const Text('Salvar'),
              onPressed: () {
                // Chama a funÃ§Ã£o _saveGoal, passando a meta
                // a ser editada (ou null se for nova)
                _saveGoal(existingGoal: goalToEdit);
              },
            ),
          ],
        );
        });
      },
    );
  }
  void _deleteGoal(Goal goal) async {
    // Primeiro, remove do banco de dados
    if (goal.id != null) {
      await _goalRepo.delete(goal.id!); // <-- EXCLUI DO BANCO
    }

    // ATUALIZA A ORDEM no banco apÃ³s excluir
    await _goalRepo.updateGoalsOrder(_goals);
  }
  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    _targetValueController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Metas'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          // Devolve a lista atualizada para a HomeScreen
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_outlined),
            onPressed: () {},
          )
        ],
      ),
      body: ReorderableListView(
        padding: const EdgeInsets.all(16.0),
        proxyDecorator: (Widget child, int index, Animation<double> animation) {
          return Material(
            elevation: 4.0,
            borderRadius: BorderRadius.circular(15.0),
            color: AppColors.white,
            shadowColor: Colors.black.withAlpha(26),
            child: child,
          );
        },
        onReorder: (int oldIndex, int newIndex)async {
          setState(() {
            if (newIndex > oldIndex) {
              newIndex -= 1;
            }
            final Goal item = _goals.removeAt(oldIndex);
            _goals.insert(newIndex, item);
          });
          await _goalRepo.updateGoalsOrder(_goals);
        },
        children: List.generate(_goals.length, (index) {
          final goal = _goals[index];
          return Dismissible(
            key: ValueKey(goal),
            direction: DismissDirection.startToEnd,

            onDismissed: (direction) {
              final Goal removedGoal = goal;
              final int removedIndex = index;
              setState(() {
                _goals.remove(removedGoal);
              });
              ScaffoldMessenger.of(context).removeCurrentSnackBar();
              // Mostra uma confirmaÃ§Ã£o "Undo"
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text("Meta '${goal.title}' excluÃ­da"),
                  action: SnackBarAction(
                    label: 'DESFAZER',
                    onPressed: () {
                      _undoDelete(removedGoal, removedIndex);
                    },
                  ),

                ),
              ).closed.then((reason) {

                if (reason != SnackBarClosedReason.action) {
                  // Se o SnackBar fechou por tempo, ou
                  // o usuÃ¡rio o dispensou, etc...
                  // ...EXCLUIR PERMANENTEMENTE.
                  _deleteGoal(removedGoal);
                }
              });
            },

            background: Container(
              color: Colors.red,
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              alignment: Alignment.centerLeft,
              child: const Icon(
                Icons.delete,
                color: Colors.white,
              ),
            ),

            child: _GoalListItem(
              // key: ValueKey(goal)
              goal: goal,
              index: index,
              onEditPressed: () {
                _showGoalDialog(goalToEdit: goal);
              },
            ),
          );
        }),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'goals_add_fab',
        onPressed: () {
          _showGoalDialog();
        },
        backgroundColor: AppColors.primaryOrange,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}

class _GoalListItem extends StatelessWidget {
  const _GoalListItem({
    //super.key,
    required this.goal,
    required this.index,
    required this.onEditPressed,
  });

  final Goal goal;
  final int index;
  final VoidCallback onEditPressed;

  String _targetText(Goal g) {
    switch (g.type) {
      case GoalType.runsCount:
        return '${g.targetValue.toInt()} corridas';
      case GoalType.distanceKm:
        return '${g.targetValue.toStringAsFixed(1)} km';
      case GoalType.durationH:
        final v = g.targetValue;
        if (v % 1 == 0) {
          return '${v.toInt()} h';
        }
        final m = (v * 60).round();
        return '$m min';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shadowColor: Colors.black.withAlpha(26),
      color: AppColors.white,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  goal.title,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkBlue),
                ),
                const Spacer(),
                Text(
                  goal.progressPercentage,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkBlue),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  // 3. Conecta o callback ao botÃ£o
                  onPressed: onEditPressed,
                ),
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.only(right: 8.0),
                    child: Icon(Icons.drag_handle, color: AppColors.grey),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                goal.subtitle + ' - Alvo: ' + _targetText(goal),
                style: const TextStyle(color: AppColors.grey),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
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
          ],
        ),
      ),
    );
  }
}








