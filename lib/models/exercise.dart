// lib/models/exercise.dart
// ✅ Все модели комплексов упражнений теперь в этом файле

// 📚 Базовое упражнение
class Exercise {
  final int? id;
  final String name;
  final String? description;
  final String? imageUrl;
  final String category;  // running, walking, cycling, strength
  final String? muscleGroup;

  Exercise({
    this.id,
    required this.name,
    this.description,
    this.imageUrl,
    this.category = 'strength',
    this.muscleGroup,
  });

  Map<String, dynamic> toMap({bool forInsert = false}) {
    final data = <String, dynamic>{
      'name': name,
      'description': description,
      'image_url': imageUrl,
      'category': category,
      'muscle_group': muscleGroup,
    };
    if (id != null) data['id'] = id;
    return data;
  }

  factory Exercise.fromMap(Map<String, dynamic> map) {
    return Exercise(
      id: map['id'] as int?,
      name: map['name'] as String? ?? '',
      description: map['description'] as String?,
      imageUrl: map['image_url'] as String?,
      category: map['category'] as String? ?? 'strength',
      muscleGroup: map['muscle_group'] as String?,
    );
  }
}

// 🏋️ Комплекс упражнений
class WorkoutComplex {
  final int? id;
  final int userId;
  final String name;
  final String? description;
  final String? imageUrl;
  final String activityType;  // running, walking, cycling
  final DateTime? createdAt;

  WorkoutComplex({
    this.id,
    required this.userId,
    required this.name,
    this.description,
    this.imageUrl,
    this.activityType = 'running',
    this.createdAt,
  });

  Map<String, dynamic> toMap({bool forInsert = false}) {
    final data = <String, dynamic>{
      'user_id': userId,
      'name': name,
      'description': description,
      'image_url': imageUrl,
      'activity_type': activityType,
    };
    if (!forInsert && createdAt != null) {
      data['created_at'] = createdAt?.toIso8601String();
    }
    if (id != null) data['id'] = id;
    return data;
  }

  factory WorkoutComplex.fromMap(Map<String, dynamic> map) {
    return WorkoutComplex(
      id: map['id'] as int?,
      userId: map['user_id'] as int,
      name: map['name'] as String? ?? '',
      description: map['description'] as String?,
      imageUrl: map['image_url'] as String?,
      activityType: map['activity_type'] as String? ?? 'running',
      createdAt: map['created_at'] != null 
          ? DateTime.tryParse(map['created_at'].toString()) 
          : null,
    );
  }
}

// 🔗 Связь комплекса и упражнения с параметрами
class ComplexExercise {
  final int? id;
  final int complexId;
  final int exerciseId;
  final int sets;
  final int reps;
  final String? notes;

  ComplexExercise({
    this.id,
    required this.complexId,
    required this.exerciseId,
    this.sets = 3,
    this.reps = 10,
    this.notes,
  });

  Map<String, dynamic> toMap({bool forInsert = false}) {
    final data = <String, dynamic>{
      'complex_id': complexId,
      'exercise_id': exerciseId,
      'sets': sets,
      'reps': reps,
      'notes': notes,
    };
    if (id != null) data['id'] = id;
    return data;
  }

  factory ComplexExercise.fromMap(Map<String, dynamic> map) {
    return ComplexExercise(
      id: map['id'] as int?,
      complexId: map['complex_id'] as int,
      exerciseId: map['exercise_id'] as int,
      sets: map['sets'] as int? ?? 3,
      reps: map['reps'] as int? ?? 10,
      notes: map['notes'] as String?,
    );
  }
}

// 📦 Упражнение с параметрами для отображения в комплексе
class ExerciseWithParams {
  final Exercise exercise;
  final int sets;
  final int reps;
  final String? notes;

  ExerciseWithParams({
    required this.exercise,
    this.sets = 3,
    this.reps = 10,
    this.notes,
  });

  factory ExerciseWithParams.fromMap(Map<String, dynamic> map) {
    return ExerciseWithParams(
      exercise: Exercise.fromMap(map),
      sets: map['sets'] as int? ?? 3,
      reps: map['reps'] as int? ?? 10,
      notes: map['notes'] as String?,
    );
  }
}