import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bcrypt/bcrypt.dart';

class SupabaseService {
  static final SupabaseService instance = SupabaseService._init();
  late final SupabaseClient _client;

  SupabaseService._init();

  Future<void> initialize() async {
    await Supabase.initialize(
      url: 'https://heqvltmrrjeqzlqainzz.supabase.co',
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImhlcXZsdG1ycmplcXpscWFpbnp6Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzkyODQxMzEsImV4cCI6MjA5NDg2MDEzMX0.wGHXHMyY38yvqc2r2sZT7-qZW0FE4oZbY5BAXFOmLxQ',
    );
    _client = Supabase.instance.client;
  }

  SupabaseClient get client => _client;

  // 🔐 Supabase Auth (опционально)
  Future<AuthResponse> signUp(String email, String password) async {
    return await _client.auth.signUp(email: email, password: password);
  }

  Future<AuthResponse> signIn(String email, String password) async {
    return await _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() async => await _client.auth.signOut();
  User? getCurrentUser() => _client.auth.currentUser;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  // 👤 Users table methods
  Future<int?> createUser({
    required String login,
    required String password,
    String? name,
    String? email,
    String level = 'beginner',
    String preferredActivity = 'running',
    String? description,
  }) async {
    try {
      final salt = BCrypt.gensalt(logRounds: 10);
      final hashedPassword = BCrypt.hashpw(password, salt);

      final response = await _client.from('users').insert({
        'login': login,
        'password': hashedPassword,
        'name': name,
        'email': email,
        'level': level,
        'preferred_activity': preferredActivity,
        'description': description ?? '',
        'created_at': DateTime.now().toIso8601String(),
      }).select('id').single();

      return response['id'] as int?;
    } catch (e) {
      print('❌ Error creating user: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> getUserByLoginAndPassword(String login, String password) async {
    try {
      final response = await _client.from('users')
          .select()
          .eq('login', login)
          .maybeSingle();

      if (response != null) {
        final storedHash = response['password'] as String;
        if (BCrypt.checkpw(password, storedHash)) {
          final user = Map<String, dynamic>.from(response);
          user.remove('password');
          return user;
        }
      }
      return null;
    } catch (e) {
      print('❌ Error authenticating user: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> getUserById(int id) async {
    try {
      final response = await _client.from('users')
          .select()
          .eq('id', id)
          .maybeSingle();

      if (response != null) {
        final user = Map<String, dynamic>.from(response);
        user.remove('password');
        return user;
      }
      return null;
    } catch (e) {
      print('❌ Error fetching user: $e');
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> searchUsers(String query, int excludeUserId) async {
    try {
      final response = await _client.from('users')
          .select('id, login, name, email, level, preferred_activity, description, created_at')
          .ilike('login', '%$query%')
          .neq('id', excludeUserId);

      return response.map((user) {
        user.remove('password');
        return user;
      }).toList();
    } catch (e) {
      print('❌ Error searching users: $e');
      return [];
    }
  }

  Future<void> updateUser(int userId, Map<String, dynamic> data) async {
    try {
      if (data.containsKey('password') && data['password'] != null && data['password'].isNotEmpty) {
        final salt = BCrypt.gensalt(logRounds: 10);
        data['password'] = BCrypt.hashpw(data['password'], salt);
      } else if (data.containsKey('password')) {
        data.remove('password');
      }

      data.remove('id');
      data.remove('created_at');

      await _client.from('users').update(data).eq('id', userId);
    } catch (e) {
      print('❌ Error updating user: $e');
      rethrow;
    }
  }

  // 🗺️ Routes table methods
  Future<List<Map<String, dynamic>>> getRoutesByUserId(int userId) async {
    try {
      return await _client.from('routes')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
    } catch (e) {
      print('❌ Error fetching routes: $e');
      return [];
    }
  }

  Future<int?> createRoute(Map<String, dynamic> routeData) async {
    try {
      final data = Map<String, dynamic>.from(routeData);
      data.remove('id');
      data.remove('created_at');
      data.remove('updated_at');

      if (data['distance'] is num) data['distance'] = (data['distance'] as num).toDouble();
      if (data['duration'] is num) data['duration'] = (data['duration'] as num).toInt();

      final response = await _client.from('routes')
          .insert(data)
          .select('id')
          .single();

      return response['id'] as int?;
    } catch (e) {
      print('❌ Error creating route: $e');
      rethrow;
    }
  }

  Future<void> deleteRoute(int routeId) async {
    try {
      await _client.from('routes').delete().eq('id', routeId);
    } catch (e) {
      print('❌ Error deleting route: $e');
      rethrow;
    }
  }

  Future<void> updateRoute(int routeId, Map<String, dynamic> data) async {
    try {
      data.remove('id');
      data.remove('created_at');
      data.remove('user_id');

      if (data['distance'] is num) data['distance'] = (data['distance'] as num).toDouble();
      if (data['duration'] is num) data['duration'] = (data['duration'] as num).toInt();

      await _client.from('routes').update(data).eq('id', routeId);
    } catch (e) {
      print('❌ Error updating route: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> getRouteById(int routeId) async {
    try {
      return await _client.from('routes')
          .select()
          .eq('id', routeId)
          .maybeSingle();
    } catch (e) {
      print('❌ Error fetching route: $e');
      return null;
    }
  }

  // 🏋️ Workout Complexes methods
  Future<List<Map<String, dynamic>>> getWorkoutComplexesByUserId(int userId) async {
    try {
      return await _client.from('workout_complexes')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
    } catch (e) {
      print('❌ Error fetching complexes: $e');
      return [];
    }
  }

  Future<int?> createWorkoutComplex(Map<String, dynamic> complexData) async {
    try {
      final data = Map<String, dynamic>.from(complexData);
      data.remove('id');
      data.remove('created_at');

      final response = await _client.from('workout_complexes')
          .insert(data)
          .select('id')
          .single();

      return response['id'] as int?;
    } catch (e) {
      print('❌ Error creating complex: $e');
      rethrow;
    }
  }

  Future<void> deleteWorkoutComplex(int complexId) async {
    try {
      await _client.from('workout_complexes').delete().eq('id', complexId);
    } catch (e) {
      print('❌ Error deleting complex: $e');
      rethrow;
    }
  }

  /// Обновляет комплекс упражнений
  Future<void> updateWorkoutComplex(int complexId, Map<String, dynamic> data) async {
    try {
      final updateData = Map<String, dynamic>.from(data);
      updateData.remove('id');
      updateData.remove('created_at');
      updateData.remove('user_id');
      
      await _client.from('workout_complexes').update(updateData).eq('id', complexId);
    } catch (e) {
      print('❌ Error updating complex: $e');
      rethrow;
    }
  }

  // 📚 Exercises methods
  Future<List<Map<String, dynamic>>> getAllExercises() async {
    try {
      return await _client.from('exercises').select().order('name');
    } catch (e) {
      print('❌ Error fetching exercises: $e');
      return [];
    }
  }

  Future<void> addExerciseToComplex({
    required int complexId,
    required int exerciseId,
    required int sets,
    required int reps,
    String? notes,
  }) async {
    try {
      await _client.from('complex_exercises').insert({
        'complex_id': complexId,
        'exercise_id': exerciseId,
        'sets': sets,
        'reps': reps,
        'notes': notes,
      });
    } catch (e) {
      print('❌ Error adding exercise to complex: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getExercisesByComplexId(int complexId) async {
    try {
      final response = await _client.rpc('get_complex_exercises', params: {
        'p_complex_id': complexId,
      });
      return response as List<Map<String, dynamic>>;
    } catch (e) {
      // Fallback: manual join if RPC function doesn't exist
      final complexEx = await _client.from('complex_exercises')
          .select('exercise_id, sets, reps, notes')
          .eq('complex_id', complexId);
      
      final exercises = <Map<String, dynamic>>[];
      for (final ce in complexEx) {
        final ex = await _client.from('exercises')
            .select()
            .eq('id', ce['exercise_id'])
            .maybeSingle();
        if (ex != null) {
          exercises.add({
            ...ex,
            'sets': ce['sets'],
            'reps': ce['reps'],
            'notes': ce['notes'],
          });
        }
      }
      return exercises;
    }
  }

  // 🔧 Утилиты
  static List<double>? parsePoint(dynamic value) {
    if (value == null) return null;
    if (value is List) return value.map((e) => (e as num).toDouble()).toList();
    return null;
  }

  static List<List<double>>? parseGeometry(dynamic value) {
    if (value == null) return null;
    if (value is List) {
      return value.where((e) => e is List)
          .map((e) => (e as List).map((c) => (c as num).toDouble()).toList())
          .toList();
    }
    return null;
  }

  static DateTime? parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}