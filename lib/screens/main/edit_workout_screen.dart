import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../models/route.dart' as rm;
import '../../models/exercise.dart';

class EditWorkoutScreen extends StatefulWidget {
  final dynamic workout; // RouteModel или WorkoutComplex
  final bool isRoute; // true = маршрут, false = комплекс

  const EditWorkoutScreen({
    super.key,
    required this.workout,
    required this.isRoute,
  });

  @override
  State<EditWorkoutScreen> createState() => _EditWorkoutScreenState();
}

class _EditWorkoutScreenState extends State<EditWorkoutScreen> {
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  String? _photoPath;
  
  // Для маршрутов
  List<LatLng> _routePoints = [];
  List<LatLng> _markers = [];
  double _distanceKm = 0;
  int _durationMin = 0;
  
  // Для комплексов
  List<ExerciseWithParams> _exercises = [];
  
  String _locale = 'ru';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLocale();
    _initializeData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadLocale() async {
    final prefs = await SharedPreferences.getInstance();
    final locale = prefs.getString('app_locale') ?? 'ru';
    if (mounted) {
      setState(() {
        _locale = locale;
      });
    }
  }

  void _initializeData() {
    if (widget.isRoute) {
      // 🗺️ Маршрут
      final route = widget.workout as rm.RouteModel;
      _nameController = TextEditingController(text: route.name);
      _descriptionController = TextEditingController(text: route.description ?? '');
      _photoPath = route.photoPath;
      _distanceKm = route.distance;
      _durationMin = route.duration;
      
      // Загружаем точки маршрута
      if (route.geometry != null) {
        _routePoints = route.geometry!
            .map((c) => LatLng(c[1], c[0]))
            .toList();
        if (_routePoints.isNotEmpty) {
          _markers = [_routePoints.first, _routePoints.last];
        }
      }
    } else {
      // 💪 Комплекс упражнений
      final complex = widget.workout as WorkoutComplex;
      _nameController = TextEditingController(text: complex.name);
      _descriptionController = TextEditingController(text: complex.description ?? '');
      _photoPath = complex.imageUrl;
      
      // Загружаем упражнения
      _loadExercises();
      return; // Выходим, т.к. _loadExercises вызовет setState
    }
    
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _loadExercises() async {
    if (widget.isRoute) return;
    
    final complex = widget.workout as WorkoutComplex;
    try {
      final exercises = await context.read<AuthProvider>().getExercisesByComplexId(complex.id!);
      
      if (mounted) {
        setState(() {
          _exercises = exercises;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Ошибка загрузки упражнений: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _getText(String ru, String en) {
    return _locale == 'ru' ? ru : en;
  }

  // 📸 Фото
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      setState(() {
        _photoPath = picked.path;
      });
    }
  }

  // 💾 Сохранение изменений
  Future<void> _saveChanges() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getText('Введите название', 'Enter a name'))),
      );
      return;
    }

    try {
      if (widget.isRoute) {
        // 🗺️ Обновляем маршрут
        final route = widget.workout as rm.RouteModel;
        final updatedRoute = rm.RouteModel(
          id: route.id,
          userId: route.userId,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim().isNotEmpty 
              ? _descriptionController.text 
              : null,
          photoPath: _photoPath,
          startPoint: route.startPoint,
          endPoint: route.endPoint,
          geometry: route.geometry,
          distance: route.distance,
          duration: route.duration,
          activityType: route.activityType,
          createdAt: route.createdAt,
        );

        await context.read<AuthProvider>().updateRoute(
          route.id!,
          updatedRoute.toMap(),
        );
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_getText('✅ Изменения сохранены!', '✅ Changes saved!'))),
          );
          Navigator.pop(context, true); // Возвращаем true, что изменения сохранены
        }
      } else {
        // 💪 Обновляем комплекс
        final complex = widget.workout as WorkoutComplex;
        final updatedComplex = WorkoutComplex(
          id: complex.id,
          userId: complex.userId,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim().isNotEmpty 
              ? _descriptionController.text 
              : null,
          imageUrl: _photoPath,
          activityType: complex.activityType,
          createdAt: complex.createdAt,
        );

        await context.read<AuthProvider>().updateWorkoutComplex(
          complex.id!,
          updatedComplex.toMap(),
        );
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_getText('✅ Изменения сохранены!', '✅ Changes saved!'))),
          );
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка: $e')),
        );
      }
    }
  }

  // 🗺️ UI для редактирования маршрута
  Widget _buildRouteContent(ThemeData theme) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🗺️ Карта (только просмотр)
          if (_routePoints.isNotEmpty)
            SizedBox(
              height: 250,
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: _routePoints.isNotEmpty ? _routePoints[0] : const LatLng(55.75, 37.62),
                  initialZoom: 12,
                ),
                children: [
                  TileLayer(
                    urlTemplate: "https://tile.openstreetmap.de/{z}/{x}/{y}.png",
                    userAgentPackageName: 'com.example.trackfit',
                  ),
                  MarkerLayer(
                    markers: [
                      if (_markers.isNotEmpty)
                        Marker(
                          width: 40,
                          height: 40,
                          point: _markers.first,
                          child: const Icon(Icons.play_circle, color: Colors.green, size: 32),
                        ),
                      if (_markers.length > 1)
                        Marker(
                          width: 40,
                          height: 40,
                          point: _markers.last,
                          child: const Icon(Icons.flag, color: Colors.red, size: 32),
                        ),
                    ],
                  ),
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _routePoints,
                        strokeWidth: 4,
                        color: Colors.green[700]!,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          
          const SizedBox(height: 16),

          // 📊 Информация о маршруте (только просмотр)
          if (_distanceKm > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Icon(Icons.straighten, size: 24),
                        const SizedBox(height: 4),
                        Text(
                          '${_distanceKm.toStringAsFixed(1)} км',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const Text('Дистанция', style: TextStyle(fontSize: 12)),
                      ],
                    ),
                    Column(
                      children: [
                        const Icon(Icons.schedule, size: 24),
                        const SizedBox(height: 4),
                        Text(
                          '$_durationMin мин',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const Text('Время', style: TextStyle(fontSize: 12)),
                      ],
                    ),
                    Column(
                      children: [
                        const Icon(Icons.flag, size: 24),
                        const SizedBox(height: 4),
                        Text(
                          '${_markers.length}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const Text('Точек', style: TextStyle(fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          
          const SizedBox(height: 24),

          // 📝 Название (можно редактировать)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: _getText('Название *', 'Name *'),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.edit),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 📄 Описание (можно редактировать)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: _getText('Описание', 'Description'),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.description),
              ),
              maxLines: 3,
            ),
          ),
          const SizedBox(height: 16),

          // 📸 Фото (можно изменить)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Фото', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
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
                              Text(
                                _getText('Нажмите, чтобы добавить фото', 'Tap to add photo'),
                                style: TextStyle(color: theme.colorScheme.primary),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 🔘 Кнопки
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    label: const Text('Отмена'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _saveChanges,
                    icon: const Icon(Icons.save),
                    label: Text(_getText('Сохранить', 'Save')),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // 💪 UI для редактирования комплекса
  Widget _buildComplexContent(ThemeData theme) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 📸 Фото (можно изменить)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Фото', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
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
                              Text(
                                _getText('Нажмите, чтобы добавить фото', 'Tap to add photo'),
                                style: TextStyle(color: theme.colorScheme.primary),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 📝 Название (можно редактировать)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: _getText('Название *', 'Name *'),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.edit),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 📄 Описание (можно редактировать)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: _getText('Описание', 'Description'),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.description),
              ),
              maxLines: 3,
            ),
          ),
          const SizedBox(height: 24),

          // 💪 Упражнения (только просмотр)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  _getText('Упражнения (${_exercises.length})', 'Exercises (${_exercises.length})'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _getText('Только просмотр', 'View only'),
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          if (_exercises.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('Нет упражнений', style: TextStyle(color: Colors.grey)),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: _exercises.map((e) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.exercise.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          if (e.exercise.description != null)
                            Text(e.exercise.description!, style: TextStyle(color: theme.hintColor, fontSize: 12)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text('${_getText('Подходы:', 'Sets:')} ${e.sets}'),
                              ),
                              Expanded(
                                child: Text('${_getText('Повторения:', 'Reps:')} ${e.reps}'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          const SizedBox(height: 24),

          // 🔘 Кнопки
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    label: const Text('Отмена'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _saveChanges,
                    icon: const Icon(Icons.save),
                    label: Text(_getText('Сохранить', 'Save')),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_getText('Редактировать', 'Edit')),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : widget.isRoute
              ? _buildRouteContent(theme)
              : _buildComplexContent(theme),
    );
  }
}