import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/supabase_service.dart';
import '../models/user.dart';
import '../models/route.dart' as rm;
import '../models/exercise.dart';

class AuthProvider with ChangeNotifier {
  int? _userId;
  final _storage = const FlutterSecureStorage();
  final _supabase = SupabaseService.instance;

  Future<void> initialize() async {
    await _supabase.initialize();
    
    final String? idStr = await _storage.read(key: 'user_id');
    if (idStr != null) {
      _userId = int.parse(idStr);
    }
  }

  Future<void> login(String login, String password) async {
    try {
      final user = await _supabase.getUserByLoginAndPassword(login, password);
      if (user != null) {
        _userId = user['id'] as int;
        await _storage.write(key: 'user_id', value: _userId.toString());
        notifyListeners();
      } else {
        throw Exception('Неверный login или пароль');
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Ошибка при входе: $e');
    }
  }

  Future<void> register({
    required String login,
    required String password,
    String? name,
    String? email,
    String level = 'beginner',
    String preferredActivity = 'running',
    String? description,
  }) async {
    try {
      final userId = await _supabase.createUser(
        login: login,
        password: password,
        name: name,
        email: email,
        level: level,
        preferredActivity: preferredActivity,
        description: description,
      );

      if (userId == null) {
        throw Exception('Не удалось зарегистрировать пользователя');
      }
    } catch (e) {
      final errorMsg = e.toString().toLowerCase();
      if (errorMsg.contains('duplicate') || 
          errorMsg.contains('unique') || 
          errorMsg.contains('23505')) {
        throw Exception('Пользователь с таким логином уже существует');
      }
      print('Ошибка регистрации: $e');
      throw Exception('Не удалось зарегистрировать пользователя: $e');
    }
  }

  Future<void> logout() async {
    _userId = null;
    await _storage.delete(key: 'user_id');
    await _supabase.signOut();
    notifyListeners();
  }

  Future<int?> getCurrentUserId() async {
    if (_userId != null) return _userId;
    final String? idStr = await _storage.read(key: 'user_id');
    _userId = idStr != null ? int.parse(idStr) : null;
    return _userId;
  }

  Future<User?> getUserById(int id) async {
    final data = await _supabase.getUserById(id);
    if (data == null) return null;
    return User.fromMap(data);
  }

  Future<List<User>> searchUsers(String query) async {
    final myId = await getCurrentUserId() ?? -1;
    final users = await _supabase.searchUsers(query, myId);
    return users.map((e) => User.fromMap(e)).toList();
  }

  Future<void> updateUser(User user) async {
    final userId = await getCurrentUserId();
    if (userId == null) return;
    await _supabase.updateUser(userId, user.toMap());
    notifyListeners();
  }

  // 🗺️ Route methods
  Future<List<rm.RouteModel>> getRoutesByUserId(int userId) async {
    final data = await _supabase.getRoutesByUserId(userId);
    return data.map((e) => rm.RouteModel.fromMap(e)).toList();
  }

  Future<int?> createRoute(Map<String, dynamic> routeData) async {
    return await _supabase.createRoute(routeData);
  }

  Future<void> deleteRoute(int routeId) async {
    await _supabase.deleteRoute(routeId);
  }

  // 🗺️ Update route
  Future<void> updateRoute(int routeId, Map<String, dynamic> data) async {
    await _supabase.updateRoute(routeId, data);
  }

  // 🏋️ Workout Complexes methods
  Future<List<WorkoutComplex>> getWorkoutComplexesByUserId(int userId) async {
    final data = await _supabase.getWorkoutComplexesByUserId(userId);
    return data.map((e) => WorkoutComplex.fromMap(e)).toList();
  }

  Future<int?> createWorkoutComplex(Map<String, dynamic> complexData) async {
    return await _supabase.createWorkoutComplex(complexData);
  }

  Future<void> deleteWorkoutComplex(int complexId) async {
    await _supabase.deleteWorkoutComplex(complexId);
  }

  // 💪 Update workout complex
  Future<void> updateWorkoutComplex(int complexId, Map<String, dynamic> data) async {
    await _supabase.updateWorkoutComplex(complexId, data);
  }

  // 📚 Exercises methods
  Future<List<Exercise>> getAllExercises() async {
    final data = await _supabase.getAllExercises();
    return data.map((e) => Exercise.fromMap(e)).toList();
  }

  Future<void> addExerciseToComplex({
    required int complexId,
    required int exerciseId,
    required int sets,
    required int reps,
    String? notes,
  }) async {
    await _supabase.addExerciseToComplex(
      complexId: complexId,
      exerciseId: exerciseId,
      sets: sets,
      reps: reps,
      notes: notes,
    );
  }

  Future<List<ExerciseWithParams>> getExercisesByComplexId(int complexId) async {
    final data = await _supabase.getExercisesByComplexId(complexId);
    return data.map((e) => ExerciseWithParams.fromMap(e)).toList();
  }
}