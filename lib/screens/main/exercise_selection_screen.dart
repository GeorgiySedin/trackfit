import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/exercise.dart';
import 'create_route_screen.dart';

class ExerciseSelectionScreen extends StatefulWidget {
  final List<SelectedExercise> selectedExercises;

  const ExerciseSelectionScreen({super.key, required this.selectedExercises});

  @override
  State<ExerciseSelectionScreen> createState() => _ExerciseSelectionScreenState();
}

class _ExerciseSelectionScreenState extends State<ExerciseSelectionScreen> {
  final _searchController = TextEditingController();
  late Future<List<Exercise>> _exercisesFuture;
  String _categoryFilter = 'all';
  final Map<int, SelectedExercise> _allSelectedExercises = {}; // ✅ Храним ВСЕ выбранные упражнения

  @override
  void initState() {
    super.initState();
    // Инициализируем уже выбранные упражнения
    for (final se in widget.selectedExercises) {
      if (se.exercise.id != null) {
        _allSelectedExercises[se.exercise.id!] = se;
      }
    }
    _loadExercises();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadExercises() {
    setState(() {
      _exercisesFuture = _fetchExercises();
    });
  }

  Future<List<Exercise>> _fetchExercises() async {
    final query = _searchController.text.trim();
    final exercises = await Provider.of<AuthProvider>(context, listen: false).getAllExercises();
    
    var filtered = exercises;
    
    if (_categoryFilter != 'all') {
      filtered = filtered.where((e) => e.category == _categoryFilter).toList();
    }
    
    if (query.isNotEmpty) {
      filtered = filtered.where((e) => e.name.toLowerCase().contains(query.toLowerCase())).toList();
    }
    
    return filtered;
  }

  void _toggleExercise(Exercise exercise) {
    if (exercise.id == null) return;
    
    setState(() {
      if (_allSelectedExercises.containsKey(exercise.id!)) {
        // Уже выбрано — удаляем
        _allSelectedExercises.remove(exercise.id!);
      } else {
        // Не выбрано — добавляем с параметрами по умолчанию
        _allSelectedExercises[exercise.id!] = SelectedExercise(
          exercise: exercise,
          sets: 3,
          reps: 10,
        );
      }
    });
  }

  String _getCategoryIcon(String category) {
    switch (category) {
      case 'running': return '🏃';
      case 'walking': return '🚶';
      case 'cycling': return '🚴';
      default: return '💪';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Выбор упражнений'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: () {
              // ✅ Возвращаем ВСЕ выбранные упражнения
              Navigator.pop(context, _allSelectedExercises.values.toList());
            },
            child: Text(
              'Готово (${_allSelectedExercises.length})',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // 🔍 Поиск
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Поиск упражнений...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          _loadExercises();
                        },
                      )
                    : null,
              ),
              onChanged: (_) => _loadExercises(),
            ),
          ),

          // 🔘 Фильтры категорий
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _buildCategoryChip('Все', 'all'),
                const SizedBox(width: 8),
                _buildCategoryChip('💪 Силовые', 'strength'),
                const SizedBox(width: 8),
                _buildCategoryChip('🏃 Бег', 'running'),
                const SizedBox(width: 8),
                _buildCategoryChip('🚶 Ходьба', 'walking'),
                const SizedBox(width: 8),
                _buildCategoryChip('🚴 Велосипед', 'cycling'),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 📋 Список упражнений
          Expanded(
            child: FutureBuilder<List<Exercise>>(
              future: _exercisesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Ошибка: ${snapshot.error}'));
                }

                final exercises = snapshot.data ?? [];

                if (exercises.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off, size: 48, color: theme.hintColor),
                        const SizedBox(height: 8),
                        Text('Упражнения не найдены', style: TextStyle(color: theme.hintColor)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: exercises.length,
                  itemBuilder: (context, index) {
                    final e = exercises[index];
                    final isSelected = e.id != null && _allSelectedExercises.containsKey(e.id!);
                    
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                          child: Text(_getCategoryIcon(e.category), style: const TextStyle(fontSize: 18)),
                        ),
                        title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                        subtitle: e.description != null
                            ? Text(e.description!, maxLines: 2, overflow: TextOverflow.ellipsis)
                            : null,
                        trailing: Checkbox(
                          value: isSelected,
                          onChanged: (_) => _toggleExercise(e),
                          activeColor: theme.colorScheme.primary,
                        ),
                        onTap: () => _toggleExercise(e),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String label, String value) {
    final isSelected = _categoryFilter == value;
    final theme = Theme.of(context);
    
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _categoryFilter = selected ? value : 'all';
          _loadExercises();
        });
      },
      selectedColor: theme.colorScheme.primary.withOpacity(0.2),
      checkmarkColor: theme.colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected ? theme.colorScheme.primary : theme.textTheme.bodyMedium?.color,
      ),
    );
  }
}