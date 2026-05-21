import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../../providers/auth_provider.dart';
import '../../models/exercise.dart';  // ✅ Все модели отсюда (WorkoutComplex, Exercise, etc.)
import 'exercise_selection_screen.dart';

class CreateWorkoutComplexScreen extends StatefulWidget {
  const CreateWorkoutComplexScreen({super.key});  // ✅ const конструктор

  @override
  State<CreateWorkoutComplexScreen> createState() => _CreateWorkoutComplexScreenState();
}

class _CreateWorkoutComplexScreenState extends State<CreateWorkoutComplexScreen> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _selectedActivity = 'running';
  String? _photoPath;
  final List<SelectedExercise> _selectedExercises = [];

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      setState(() {
        _photoPath = picked.path;
      });
    }
  }

  Future<void> _selectExercises() async {
    final result = await Navigator.push<List<SelectedExercise>>(
      context,
      MaterialPageRoute(builder: (_) => ExerciseSelectionScreen(selectedExercises: _selectedExercises)),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedExercises.clear();
        _selectedExercises.addAll(result);
      });
    }
  }

  void _removeExercise(int index) {
    setState(() {
      _selectedExercises.removeAt(index);
    });
  }

  void _updateExerciseParams(int index, int sets, int reps) {
    setState(() {
      _selectedExercises[index] = _selectedExercises[index].copyWith(sets: sets, reps: reps);
    });
  }

  Future<void> _saveComplex() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите название комплекса')),
      );
      return;
    }

    if (_selectedExercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Добавьте хотя бы одно упражнение')),
      );
      return;
    }

    final userId = await context.read<AuthProvider>().getCurrentUserId();
    if (userId == null) return;

    try {
      final complex = WorkoutComplex(
        userId: userId,
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim().isNotEmpty ? _descriptionController.text : null,
        imageUrl: _photoPath,
        activityType: _selectedActivity,
      );

      final complexId = await context.read<AuthProvider>().createWorkoutComplex(complex.toMap(forInsert: true));
      if (complexId == null) throw Exception('Не удалось создать комплекс');

      for (final se in _selectedExercises) {
        await context.read<AuthProvider>().addExerciseToComplex(
          complexId: complexId,
          exerciseId: se.exercise.id!,
          sets: se.sets,
          reps: se.reps,
          notes: se.notes,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Комплекс сохранён!')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Новый комплекс'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: _saveComplex,
            child: const Text('Добавить', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.primary.withOpacity(0.3)),
                ),
                child: _photoPath != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(File(_photoPath!), fit: BoxFit.cover),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate, size: 40, color: theme.colorScheme.primary),
                          const SizedBox(height: 8),
                          Text('Добавить фото', style: TextStyle(color: theme.colorScheme.primary)),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 24),

            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Название комплекса *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Описание',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              value: _selectedActivity,
              decoration: const InputDecoration(
                labelText: 'Тип тренировки',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(value: 'running', child: Text('🏃 Бег')),
                DropdownMenuItem(value: 'walking', child: Text('🚶 Ходьба')),
                DropdownMenuItem(value: 'cycling', child: Text('🚴 Велосипед')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _selectedActivity = value;
                  });
                }
              },
            ),
            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Упражнения (${_selectedExercises.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                TextButton.icon(
                  onPressed: _selectExercises,
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('Добавить'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (_selectedExercises.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: theme.dividerColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text('Нет выбранных упражнений', style: TextStyle(color: theme.hintColor)),
                ),
              )
            else
              ..._selectedExercises.asMap().entries.map((entry) {
                final index = entry.key;
                final se = entry.value;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(se.exercise.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.red, size: 20),
                              onPressed: () => _removeExercise(index),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                        if (se.exercise.description != null)
                          Text(se.exercise.description!, style: TextStyle(color: theme.hintColor, fontSize: 12)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Text('Подходы:'),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 60,
                                    child: TextField(
                                      keyboardType: TextInputType.number,
                                      controller: TextEditingController(text: se.sets.toString()),
                                      textAlign: TextAlign.center,
                                      decoration: const InputDecoration(
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      ),
                                      onChanged: (value) {
                                        final sets = int.tryParse(value) ?? 1;
                                        _updateExerciseParams(index, sets.clamp(1, 10), se.reps);
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Row(
                                children: [
                                  const Text('Повторения:'),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 60,
                                    child: TextField(
                                      keyboardType: TextInputType.number,
                                      controller: TextEditingController(text: se.reps.toString()),
                                      textAlign: TextAlign.center,
                                      decoration: const InputDecoration(
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      ),
                                      onChanged: (value) {
                                        final reps = int.tryParse(value) ?? 1;
                                        _updateExerciseParams(index, se.sets, reps.clamp(1, 100));
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (se.notes != null && se.notes!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text('📝 ${se.notes}', style: TextStyle(fontSize: 12, color: theme.hintColor)),
                          ),
                      ],
                    ),
                  ),
                );
              }).toList(),

            const SizedBox(height: 90),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _selectExercises,
        icon: const Icon(Icons.fitness_center),
        label: const Text('Выбрать упражнения'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
    );
  }
}

class SelectedExercise {
  final Exercise exercise;
  final int sets;
  final int reps;
  final String? notes;

  SelectedExercise({
    required this.exercise,
    this.sets = 3,
    this.reps = 10,
    this.notes,
  });

  SelectedExercise copyWith({int? sets, int? reps, String? notes}) {
    return SelectedExercise(
      exercise: exercise,
      sets: sets ?? this.sets,
      reps: reps ?? this.reps,
      notes: notes ?? this.notes,
    );
  }
}