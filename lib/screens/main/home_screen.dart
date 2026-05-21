import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../widgets/custom_drawer.dart';
import '../../providers/auth_provider.dart';
import '../../models/route.dart' as rm;
import '../../models/exercise.dart';
import 'create_route_screen.dart';
import 'route_map_screen.dart';
import 'edit_workout_screen.dart';

class HomeScreen extends StatefulWidget {
  final bool guestMode;

  const HomeScreen({super.key, this.guestMode = false});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isSearching = false;
  final _searchController = TextEditingController();
  late Future<List<rm.RouteModel>> _routesFuture;
  List<rm.RouteModel> _allRoutes = [];
  List<rm.RouteModel> _filteredRoutes = [];
  String _locale = 'ru';

  bool get _isGuest => widget.guestMode;

  @override
  void initState() {
    super.initState();
    _loadLocaleAndRoutes();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLocaleAndRoutes() async {
    final prefs = await SharedPreferences.getInstance();
    final locale = prefs.getString('app_locale') ?? 'ru';
    if (mounted) {
      setState(() {
        _locale = locale;
      });
    }
    _loadRoutes();
  }

  void _loadRoutes() {
    setState(() {
      _routesFuture = _fetchRoutes();
    });
  }

  Future<void> _deleteRoute(rm.RouteModel route) async {
    if (route.id == null) return;
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_getText('Удалить тренировку?', 'Delete workout?')),
        content: Text(_getText(
          '"${route.name}" будет удалена без возможности восстановления.',
          '"${route.name}" will be deleted permanently.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_getText('Отмена', 'Cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(
              _getText('Удалить', 'Delete'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await context.read<AuthProvider>().deleteRoute(route.id!);
      _loadRoutes();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getText('✅ Удалено', '✅ Deleted'))),
      );
    }
  }

  Future<List<rm.RouteModel>> _fetchRoutes() async {
    if (_isGuest) return [];

    final userId = await Provider.of<AuthProvider>(context, listen: false).getCurrentUserId();
    if (userId == null) return [];

    final routesData = await context.read<AuthProvider>().getRoutesByUserId(userId);
    final routes = routesData;

    _allRoutes = routes;
    _filteredRoutes = routes;
    return routes;
  }

  void _filterRoutes(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredRoutes = _allRoutes;
      } else {
        _filteredRoutes = _allRoutes
            .where((route) => route.name.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  String _getText(String ru, String en) {
    return _locale == 'ru' ? ru : en;
  }

  String _formatDateTime(DateTime? date) {
    if (date == null) return '';
    final months = _locale == 'ru'
        ? ['янв', 'фев', 'мар', 'апр', 'май', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек']
        : ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final month = months[date.month - 1];
    return '${date.day} $month, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildActionIconButton(IconData icon, String label, VoidCallback onPressed, {Color? color}) {
    final theme = Theme.of(context);
    return Column(
      children: [
        IconButton(
          icon: Icon(icon, color: color ?? theme.colorScheme.primary),
          onPressed: onPressed,
          splashRadius: 20,
        ),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: theme.textTheme.bodySmall?.color),
        ),
      ],
    );
  }

  // ✅ Новый метод для отображения силовой тренировки
  Widget _buildStrengthWorkoutCard(ThemeData theme, rm.RouteModel route) {
    return FutureBuilder<List<ExerciseWithParams>>(
      future: context.read<AuthProvider>().getExercisesByComplexId(route.id!),
      builder: (context, snapshot) {
        final exercises = snapshot.data ?? [];
        
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 📅 Заголовок с датой
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        route.name,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      _formatDateTime(route.createdAt),
                      style: TextStyle(fontSize: 11, color: theme.hintColor),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // 📄 Описание
                if (route.description != null && route.description!.isNotEmpty)
                  Text(
                    route.description!,
                    style: TextStyle(color: theme.textTheme.bodyMedium?.color, height: 1.4),
                  ),

                const SizedBox(height: 12),

                // 🏷️ Тип тренировки
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.orange[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.fitness_center, size: 16, color: Colors.orange[900]),
                      const SizedBox(width: 4),
                      Text(
                        _getText('Силовая тренировка', 'Strength Workout'),
                        style: TextStyle(
                          color: Colors.orange[900],
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 📸 Фото (если есть)
                if (route.photoPath != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(route.photoPath!),
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 150,
                        color: theme.dividerColor,
                        child: Center(
                          child: Icon(Icons.broken_image, color: theme.hintColor),
                        ),
                      ),
                    ),
                  ),

                if (route.photoPath != null) const SizedBox(height: 12),

                // 💪 Список упражнений
                Text(
                  _getText('Упражнения:', 'Exercises:'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),

                if (exercises.isEmpty)
                  Text(
                    _getText('Нет упражнений', 'No exercises'),
                    style: TextStyle(color: theme.hintColor),
                  )
                else
                  ...exercises.map((exercise) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.colorScheme.primary.withOpacity(0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            exercise.exercise.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (exercise.exercise.description != null)
                            Text(
                              exercise.exercise.description!,
                              style: TextStyle(color: theme.hintColor, fontSize: 12),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_getText('Подходы:', 'Sets:')} ${exercise.sets}',
                                  style: const TextStyle(fontWeight: FontWeight.w500),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  '${_getText('Повторения:', 'Reps:')} ${exercise.reps}',
                                  style: const TextStyle(fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),

                const SizedBox(height: 12),

                // 🔘 Кнопки действий
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildActionIconButton(
                      Icons.edit,
                      _getText('Редактировать', 'Edit'),
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EditWorkoutScreen(
                              workout: route,
                              isRoute: false, // Это силовая тренировка
                            ),
                          ),
                        ).then((result) {
                          if (result == true && mounted) {
                            _loadRoutes();
                          }
                        });
                      },
                    ),
                    _buildActionIconButton(
                      Icons.thumb_up_outlined,
                      _getText('Нравится', 'Like'),
                      () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(_getText('Лайк поставлен', 'Liked'))),
                        );
                      },
                    ),
                    if (!_isGuest)
                      _buildActionIconButton(
                        Icons.delete,
                        _getText('Удалить', 'Delete'),
                        () => _deleteRoute(route),
                        color: Colors.red,
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: _isGuest
            ? null
            : Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.menu, color: Colors.white),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
        title: _isSearching
            ? TextField(
                controller: _searchController,
                onChanged: _filterRoutes,
                decoration: InputDecoration(
                  hintText: _getText('Поиск тренировок...', 'Search workouts...'),
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                ),
                style: const TextStyle(color: Colors.white),
                autofocus: true,
                onSubmitted: (_) {
                  setState(() {
                    _isSearching = false;
                  });
                },
              )
            : Text(_getText('Главная', 'Home'), style: const TextStyle(color: Colors.white)),
        actions: _isSearching
            ? [
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () {
                    setState(() {
                      _isSearching = false;
                      _searchController.clear();
                      _filterRoutes('');
                    });
                  },
                ),
              ]
            : [
                IconButton(
                  icon: const Icon(Icons.search, color: Colors.white),
                  onPressed: () {
                    setState(() { _isSearching = true; });
                  },
                ),
              ],
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      drawer: _isGuest ? null : const CustomDrawer(),
      body: FutureBuilder<List<rm.RouteModel>>(
        future: _routesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: theme.colorScheme.primary));
          }

          if (snapshot.hasError) {
            return Center(child: Text('Ошибка: ${snapshot.error}'));
          }

          final routes = _filteredRoutes;

          if (routes.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.fitness_center, size: 64, color: theme.colorScheme.primary.withOpacity(0.5)),
                  const SizedBox(height: 16),
                  Text(
                    _isSearching
                        ? _getText('Ничего не найдено', 'Nothing found')
                        : (_isGuest
                            ? _getText('Создайте свою первую тренировку', 'Create your first workout')
                            : _getText('Нет сохранённых тренировок', 'No saved workouts')),
                    style: TextStyle(fontSize: 18, color: theme.textTheme.bodyLarge?.color),
                    textAlign: TextAlign.center,
                  ),
                  if (!_isSearching && !_isGuest) const SizedBox(height: 8),
                  if (!_isSearching && !_isGuest)
                    Text(
                      _getText('Нажмите "+" чтобы создать тренировку', 'Press "+" to create a workout'),
                      style: TextStyle(color: theme.textTheme.bodyMedium?.color),
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 90),
            children: [
              ...routes.map((route) {
                // ✅ Проверяем тип тренировки
                final isStrength = route.activityType == 'strength';
                
                if (isStrength) {
                  // 💪 Силовая тренировка
                  return _buildStrengthWorkoutCard(theme, route);
                } else {
                  // 🗺️ Кардио (маршрут)
                  final points = route.geometry?.map((c) => LatLng(c[1], c[0])).toList() ?? [];

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                route.name,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                _formatDateTime(route.createdAt),
                                style: TextStyle(fontSize: 11, color: theme.hintColor),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          if (route.description != null && route.description!.isNotEmpty)
                            Text(
                              route.description!,
                              style: TextStyle(color: theme.textTheme.bodyMedium?.color, height: 1.4),
                            ),

                          const SizedBox(height: 12),

                          Wrap(
                            spacing: 16,
                            runSpacing: 6,
                            children: [
                              _buildStatBadge('sports', route.activityType),
                              _buildStatBadge('straighten', '${route.distance.toStringAsFixed(1)} км'),
                              _buildStatBadge('schedule', '${route.duration} мин'),
                            ],
                          ),

                          const SizedBox(height: 12),

                          if (points.isNotEmpty)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: IgnorePointer(
                                ignoring: true,
                                child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => RouteMapScreen(route: route)),
                                    );
                                  },
                                  child: SizedBox(
                                    height: 200,
                                    child: FlutterMap(
                                      options: MapOptions(
                                        initialCenter: points.isNotEmpty ? points[0] : const LatLng(55.75, 37.62),
                                        initialZoom: 11,
                                      ),
                                      children: [
                                        TileLayer(
                                          urlTemplate: 'https://tile.openstreetmap.de/{z}/{x}/{y}.png',
                                          userAgentPackageName: 'com.example.trackfit',
                                        ),
                                        PolylineLayer(
                                          polylines: [
                                            Polyline(
                                              points: points,
                                              color: Colors.green[700]!,
                                              strokeWidth: 3,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),

                          if (route.photoPath != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(
                                  File(route.photoPath!),
                                  height: 150,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Container(
                                    height: 150,
                                    color: theme.dividerColor,
                                    child: Center(
                                      child: Icon(Icons.broken_image, color: theme.hintColor),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                          const SizedBox(height: 12),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildActionIconButton(
                                Icons.edit,
                                _getText('Редактировать', 'Edit'),
                                () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => EditWorkoutScreen(
                                        workout: route,
                                        isRoute: true, // Это маршрут
                                      ),
                                    ),
                                  ).then((result) {
                                    if (result == true && mounted) {
                                      _loadRoutes();
                                    }
                                  });
                                },
                              ),
                              _buildActionIconButton(
                                Icons.thumb_up_outlined,
                                _getText('Нравится', 'Like'),
                                () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(_getText('Лайк поставлен', 'Liked'))),
                                  );
                                },
                              ),
                              _buildActionIconButton(
                                Icons.comment_outlined,
                                _getText('Комментарий', 'Comment'),
                                () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(_getText('Комментарии — в будущих версиях', 'Comments — in future versions'))),
                                  );
                                },
                              ),
                              if (!_isGuest)
                                _buildActionIconButton(
                                  Icons.delete,
                                  _getText('Удалить', 'Delete'),
                                  () => _deleteRoute(route),
                                  color: Colors.red,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }
              }).toList(),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => CreateRouteScreen(guestMode: _isGuest)),
          ).then((_) {
            if (mounted && !_isGuest) _loadRoutes();
          });
        },
        child: const Icon(Icons.add, size: 32),
        backgroundColor: Theme.of(context).colorScheme.primary,
        elevation: 8,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildStatBadge(String iconName, String value) {
    final theme = Theme.of(context);
    IconData icon;
    switch (iconName) {
      case 'sports': icon = Icons.sports; break;
      case 'straighten': icon = Icons.straighten; break;
      case 'schedule': icon = Icons.schedule; break;
      default: icon = Icons.info;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.primary.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(value, style: TextStyle(color: theme.colorScheme.primary, fontSize: 13)),
        ],
      ),
    );
  }
}