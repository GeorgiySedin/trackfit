import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../models/route.dart' as rm;
import '../../models/exercise.dart';
import 'exercise_selection_screen.dart';

class CreateRouteScreen extends StatefulWidget {
  final bool guestMode;

  const CreateRouteScreen({super.key, this.guestMode = false});

  @override
  State<CreateRouteScreen> createState() => _CreateRouteScreenState();
}

class _CreateRouteScreenState extends State<CreateRouteScreen> {
  // 🎯 Тип тренировки
  String _workoutType = 'running'; // running, walking, cycling, strength
  
  // 🗺️ Для кардио-тренировок (с картой)
  final MapController _mapController = MapController();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  String? _photoPath;
  final List<LatLng> _markers = [];
  List<LatLng> _routePoints = [];
  double _distanceKm = 0.0;
  int _durationMin = 0;
  bool _isSearchingAddress = false;
  List<String> _addressSuggestions = [];
  
  // 💪 Для силовых тренировок (без карты)
  final List<SelectedExercise> _selectedExercises = [];
  final Map<int, TextEditingController> _setsControllers = {};
  final Map<int, TextEditingController> _repsControllers = {};
  
  // 🌐 Локализация
  String _locale = 'ru';

  bool get _isGuest => widget.guestMode;
  bool get _isCardio => _workoutType != 'strength';

  @override
  void initState() {
    super.initState();
    _loadLocale();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    for (var controller in _setsControllers.values) {
      controller.dispose();
    }
    for (var controller in _repsControllers.values) {
      controller.dispose();
    }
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

  String _getText(String ru, String en) {
    return _locale == 'ru' ? ru : en;
  }

  // 🔍 Поиск адреса с подсказками (Nominatim OpenStreetMap)
  Future<void> _searchAddress(String query) async {
    if (query.length < 3) {
      setState(() {
        _addressSuggestions = [];
      });
      return;
    }

    setState(() {
      _isSearchingAddress = true;
    });

    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?format=json&q=$query&limit=5&addressdetails=1',
      );
      
      final response = await http.get(url, headers: {
        'User-Agent': 'TrackFit/1.0',
      });

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as List;
        setState(() {
          _addressSuggestions = data.map((item) {
            final name = item['display_name'] as String;
            final shortName = name.split(',').take(2).join(',');
            return '$shortName|${item['lat']}|${item['lon']}';
          }).toList();
        });
      }
    } catch (e) {
      print('Ошибка поиска адреса: $e');
    } finally {
      setState(() {
        _isSearchingAddress = false;
      });
    }
  }

  void _selectAddress(String suggestion) {
    final parts = suggestion.split('|');
    if (parts.length == 3) {
      final lat = double.tryParse(parts[1]);
      final lon = double.tryParse(parts[2]);
      
      if (lat != null && lon != null) {
        final latLng = LatLng(lat, lon);
        
        setState(() {
          _markers.add(latLng);
          _addressController.text = parts[0];
          _addressSuggestions = [];
        });

        _mapController.move(latLng, 15);
        
        if (_markers.length >= 2) {
          _buildRoute();
        }
      }
    }
  }

  // 🔘 Переключатель типа тренировки
  Widget _buildWorkoutTypeSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildTypeChip('🏃 Бег', 'running'),
            const SizedBox(width: 8),
            _buildTypeChip('🚶 Ходьба', 'walking'),
            const SizedBox(width: 8),
            _buildTypeChip('🚴 Велосипед', 'cycling'),
            const SizedBox(width: 8),
            _buildTypeChip('💪 Силовая', 'strength'),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeChip(String label, String value) {
    final isSelected = _workoutType == value;
    final theme = Theme.of(context);
    
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _workoutType = value;
            _markers.clear();
            _routePoints.clear();
            _distanceKm = 0;
            _durationMin = 0;
            _selectedExercises.clear();
            _addressController.clear();
            _addressSuggestions.clear();
            for (var c in _setsControllers.values) c.dispose();
            for (var c in _repsControllers.values) c.dispose();
            _setsControllers.clear();
            _repsControllers.clear();
          });
        }
      },
      selectedColor: theme.colorScheme.primary.withOpacity(0.2),
      checkmarkColor: theme.colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected ? theme.colorScheme.primary : theme.textTheme.bodyMedium?.color,
      ),
    );
  }

  // 🗺️ Методы для построения маршрута (кардио)
  Future<void> _buildRoute() async {
    if (_markers.length < 2) return;

    final apiKey = dotenv.env['GRAPHHOPPER_API_KEY'];
    if (apiKey == null || apiKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getText('GraphHopper API key не задан', 'GraphHopper API key not set'))),
      );
      return;
    }

    final pointsParams = _markers.map((p) => "point=${p.latitude},${p.longitude}").join("&");
    final vehicle = _workoutType == 'cycling' ? 'bike' : 'foot';

    final url = Uri.parse(
      "https://graphhopper.com/api/1/route?$pointsParams&vehicle=$vehicle&locale=${_locale == 'ru' ? 'ru' : 'en'}&points_encoded=false&key=$apiKey",
    );

    try {
      final res = await http.get(url);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final path = data["paths"][0];

        _distanceKm = (path["distance"] as num) / 1000;
        var baseDuration = ((path["time"] as num) / 60000).round();

        if (_workoutType == 'running') {
          final timeReduction = (_distanceKm * 5).round();
          baseDuration = (baseDuration - timeReduction).clamp(1, 9999);
        }

        _durationMin = baseDuration;

        final coords = path["points"]["coordinates"] as List<dynamic>;
        final points = coords
            .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
            .toList();

        setState(() {
          _routePoints = points;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_getText('Ошибка GraphHopper: ', 'GraphHopper error: ') + '${res.statusCode}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getText('Ошибка: ', 'Error: ') + '$e')),
      );
    }
  }

  void _onMapTap(TapPosition pos, LatLng latlng) {
    if (!mounted) return;
    setState(() {
      _markers.add(latlng);
    });
    if (_markers.length >= 2) {
      _buildRoute();
    }
  }

  void _removeLastPoint() {
    if (_markers.isEmpty) return;
    setState(() {
      _markers.removeLast();
      _routePoints = [];
      _distanceKm = 0;
      _durationMin = 0;
    });
    if (_markers.length >= 2) {
      _buildRoute();
    }
  }

  // 💪 Методы для силовых тренировок
  Future<void> _selectExercises() async {
    final result = await Navigator.push<List<SelectedExercise>>(
      context,
      MaterialPageRoute(builder: (_) => ExerciseSelectionScreen(selectedExercises: _selectedExercises)),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedExercises.clear();
        _selectedExercises.addAll(result);
        
        for (var i = 0; i < _selectedExercises.length; i++) {
          if (!_setsControllers.containsKey(i)) {
            _setsControllers[i] = TextEditingController(
              text: _selectedExercises[i].sets.toString(),
            );
          }
          if (!_repsControllers.containsKey(i)) {
            _repsControllers[i] = TextEditingController(
              text: _selectedExercises[i].reps.toString(),
            );
          }
        }
      });
    }
  }

  void _removeSelectedExercise(int index) {
    setState(() {
      _selectedExercises.removeAt(index);
      _setsControllers.remove(index);
      _repsControllers.remove(index);
      _rebuildControllers();
    });
  }

  void _rebuildControllers() {
    for (var c in _setsControllers.values) c.dispose();
    for (var c in _repsControllers.values) c.dispose();
    
    _setsControllers.clear();
    _repsControllers.clear();
    
    for (var i = 0; i < _selectedExercises.length; i++) {
      _setsControllers[i] = TextEditingController(
        text: _selectedExercises[i].sets.toString(),
      );
      _repsControllers[i] = TextEditingController(
        text: _selectedExercises[i].reps.toString(),
      );
    }
  }

  void _updateExerciseParams(int index, int sets, int reps) {
    if (index >= 0 && index < _selectedExercises.length) {
      setState(() {
        _selectedExercises[index] = _selectedExercises[index].copyWith(
          sets: sets,
          reps: reps,
        );
      });
    }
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

  // 💾 Сохранение — ИСПРАВЛЕНО: силовые сохраняются в routes
  Future<void> _saveWorkout() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getText('Введите название', 'Enter a name'))),
      );
      return;
    }

    if (_isCardio && _routePoints.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getText('Постройте маршрут на карте', 'Build a route on the map'))),
      );
      return;
    }

    if (_workoutType == 'strength' && _selectedExercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getText('Добавьте хотя бы одно упражнение', 'Add at least one exercise'))),
      );
      return;
    }

    if (_isGuest) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getText('Только зарегистрированные пользователи могут сохранять', 'Only registered users can save'))),
      );
      return;
    }

    final userId = await context.read<AuthProvider>().getCurrentUserId();
    if (userId == null) return;

    try {
      // 🗺️ Для кардио: сохраняем как маршрут с геометрией
      if (_isCardio) {
        final route = rm.RouteModel(
          userId: userId,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim().isNotEmpty ? _descriptionController.text : null,
          photoPath: _photoPath,
          startPoint: _markers.isNotEmpty ? [_markers.first.longitude, _markers.first.latitude] : null,
          endPoint: _markers.isNotEmpty ? [_markers.last.longitude, _markers.last.latitude] : null,
          geometry: _routePoints.map((p) => [p.longitude, p.latitude]).toList(),
          distance: _distanceKm,
          duration: _durationMin,
          activityType: _workoutType,
          createdAt: DateTime.now(),
        );

        await context.read<AuthProvider>().createRoute(route.toMap(forInsert: true));
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_getText('✅ Маршрут сохранён!', '✅ Route saved!'))),
          );
          Navigator.pop(context);
        }
      } 
      // 💪 Для силовых: сохраняем КАК МАРШРУТ (без геометрии) + упражнения отдельно
      else {
        // 1. Сохраняем как маршрут в таблицу routes
        final route = rm.RouteModel(
          userId: userId,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim().isNotEmpty ? _descriptionController.text : null,
          photoPath: _photoPath,
          startPoint: null,
          endPoint: null,
          geometry: null,  // ✅ Нет геометрии для силовых
          distance: 0,
          duration: 0,
          activityType: 'strength',  // ✅ Тип: силовая
          createdAt: DateTime.now(),
        );

        final routeId = await context.read<AuthProvider>().createRoute(route.toMap(forInsert: true));
        if (routeId == null) throw Exception('Не удалось сохранить тренировку');

        // 2. Сохраняем упражнения в таблицу complex_exercises
        for (final se in _selectedExercises) {
          await context.read<AuthProvider>().addExerciseToComplex(
            complexId: routeId,  // ✅ Используем routeId как complexId
            exerciseId: se.exercise.id!,
            sets: se.sets,
            reps: se.reps,
            notes: se.notes,
          );
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_getText('✅ Силовая тренировка сохранена!', '✅ Strength workout saved!'))),
          );
          Navigator.pop(context);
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

  // 🎨 UI для кардио-тренировки
  Widget _buildCardioContent(ThemeData theme) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 300,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: const LatLng(55.751244, 37.618423),
                    initialZoom: 13,
                    onTap: _onMapTap,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: "https://tile.openstreetmap.de/{z}/{x}/{y}.png",
                      userAgentPackageName: 'com.example.trackfit',
                    ),
                    MarkerLayer(
                      markers: _markers
                          .map((m) => Marker(
                                width: 40,
                                height: 40,
                                point: m,
                                child: Icon(
                                  _markers.indexOf(m) == 0
                                      ? Icons.play_circle
                                      : (_markers.indexOf(m) == _markers.length - 1
                                          ? Icons.flag
                                          : Icons.location_on),
                                  color: _markers.indexOf(m) == 0
                                      ? Colors.green
                                      : (_markers.indexOf(m) == _markers.length - 1
                                          ? Colors.red
                                          : Colors.blue),
                                  size: 32,
                                ),
                              ))
                          .toList(),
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
                Positioned(
                  bottom: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text("© OpenStreetMap", style: TextStyle(fontSize: 10)),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getText('Поиск по адресу:', 'Search by address:'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _addressController,
                  decoration: InputDecoration(
                    hintText: _getText('Введите адрес...', 'Enter address...'),
                    prefixIcon: const Icon(Icons.location_on),
                    border: const OutlineInputBorder(),
                    suffixIcon: _isSearchingAddress
                        ? const Padding(
                            padding: EdgeInsets.all(8.0),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                  ),
                  onChanged: _searchAddress,
                ),
                if (_addressSuggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 150),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _addressSuggestions.length,
                      separatorBuilder: (context, index) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final suggestion = _addressSuggestions[index];
                        final displayName = suggestion.split('|')[0];
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.location_on, size: 20),
                          title: Text(displayName, style: const TextStyle(fontSize: 14)),
                          onTap: () => _selectAddress(suggestion),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              onPressed: _markers.isNotEmpty ? _removeLastPoint : null,
              icon: const Icon(Icons.undo),
              label: Text(_getText('Удалить последнюю точку', 'Remove last point')),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
              ),
            ),
          ),
          const SizedBox(height: 16),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: _getText('Название', 'Name'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _descriptionController,
                  decoration: InputDecoration(
                    labelText: _getText('Описание', 'Description'),
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GestureDetector(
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
                          Text(_getText('Добавить фото', 'Add photo'), style: TextStyle(color: theme.colorScheme.primary)),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 16),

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
                        Icon(Icons.straighten, color: theme.colorScheme.primary),
                        const SizedBox(height: 4),
                        Text(
                          '${_distanceKm.toStringAsFixed(1)} км',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        Icon(Icons.schedule, color: theme.colorScheme.primary),
                        const SizedBox(height: 4),
                        Text(
                          '$_durationMin мин',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        Icon(Icons.flag, color: theme.colorScheme.primary),
                        const SizedBox(height: 4),
                        Text(
                          '${_markers.length} ${_getText('точек', 'points')}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.close),
                    label: const Text('Отмена'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      side: BorderSide(color: theme.colorScheme.primary),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _routePoints.isEmpty ? null : _saveWorkout,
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

  // 🎨 UI для силовой тренировки
  Widget _buildStrengthContent(ThemeData theme) {
    return SingleChildScrollView(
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
                        Text(_getText('Добавить фото', 'Add photo'), style: TextStyle(color: theme.colorScheme.primary)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 24),

          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: _getText('Название комплекса *', 'Workout name *'),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _descriptionController,
            decoration: InputDecoration(
              labelText: _getText('Описание', 'Description'),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            maxLines: 3,
          ),
          const SizedBox(height: 24),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _getText('Упражнения (${_selectedExercises.length})', 'Exercises (${_selectedExercises.length})'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              TextButton.icon(
                onPressed: _selectExercises,
                icon: const Icon(Icons.add, size: 20),
                label: Text(_getText('Добавить', 'Add')),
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
                child: Text(_getText('Нет выбранных упражнений', 'No exercises selected'),
                    style: TextStyle(color: theme.hintColor)),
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
                            onPressed: () => _removeSelectedExercise(index),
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
                                  width: 70,
                                  child: TextField(
                                    keyboardType: TextInputType.number,
                                    controller: _setsControllers[index],
                                    textAlign: TextAlign.center,
                                    decoration: const InputDecoration(
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    ),
                                    onChanged: (value) {
                                      if (value.isEmpty) return;
                                      final sets = int.tryParse(value);
                                      if (sets != null && sets >= 1 && sets <= 100) {
                                        _updateExerciseParams(index, sets, se.reps);
                                      }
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
                                  width: 70,
                                  child: TextField(
                                    keyboardType: TextInputType.number,
                                    controller: _repsControllers[index],
                                    textAlign: TextAlign.center,
                                    decoration: const InputDecoration(
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    ),
                                    onChanged: (value) {
                                      if (value.isEmpty) return;
                                      final reps = int.tryParse(value);
                                      if (reps != null && reps >= 1 && reps <= 1000) {
                                        _updateExerciseParams(index, se.sets, reps);
                                      }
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

          const SizedBox(height: 24),
          
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.close),
                  label: const Text('Отмена'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                    side: BorderSide(color: theme.colorScheme.primary),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _selectedExercises.isEmpty ? null : _saveWorkout,
                  icon: const Icon(Icons.save),
                  label: Text(_getText('Сохранить', 'Save')),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isGuest
              ? _getText('Гостевой режим', 'Guest mode')
              : _getText('Новая тренировка', 'New workout'),
        ),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildWorkoutTypeSelector(),
          Expanded(
            child: _isCardio 
                ? _buildCardioContent(theme) 
                : _buildStrengthContent(theme),
          ),
        ],
      ),
    );
  }
}

// 📦 Вспомогательная модель для выбранных упражнений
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