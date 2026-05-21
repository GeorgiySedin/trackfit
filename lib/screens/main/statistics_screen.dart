// lib/screens/main/statistics_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StatisticsScreen extends StatefulWidget {
  @override
  _StatisticsScreenState createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  int _totalRoutes = 0;
  double _totalDistance = 0.0;
  int _totalDuration = 0;
  String _favoriteActivity = '—';
  int _favoriteActivityCount = 0;
  String _locale = 'ru';

  @override
  void initState() {
    super.initState();
    _loadLocaleAndStatistics();
  }

  Future<void> _loadLocaleAndStatistics() async {
    final prefs = await SharedPreferences.getInstance();
    final locale = prefs.getString('app_locale') ?? 'ru';
    if (mounted) {
      setState(() {
        _locale = locale;
      });
    }
    await _loadStatistics();
  }

  Future<void> _loadStatistics() async {
    final userId = await Provider.of<AuthProvider>(context, listen: false).getCurrentUserId();
    if (userId == null) return;

    final routesData = await context.read<AuthProvider>().getRoutesByUserId(userId);

    _totalRoutes = routesData.length;
    _totalDistance = 0.0;
    _totalDuration = 0;

    final activityCount = <String, int>{
      'Бег': 0,
      'Ходьба': 0,
      'Велосипед': 0,
    };

    for (var r in routesData) {
      final distance = r.distance;
      final duration = r.duration;
      final activity = r.activityType;

      _totalDistance += distance;
      _totalDuration += duration;

      if (activityCount.containsKey(activity)) {
        activityCount[activity] = activityCount[activity]! + 1;
      }
    }

    String? mostPopular;
    int maxCount = 0;
    activityCount.forEach((type, count) {
      if (count > maxCount) {
        maxCount = count;
        mostPopular = type;
      }
    });

    if (mostPopular != null && maxCount > 0) {
      _favoriteActivity = mostPopular ?? '—';
      _favoriteActivityCount = maxCount;
    }

    if (mounted) setState(() {});
  }

  String _getText(String ru, String en) {
    return _locale == 'ru' ? ru : en;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_getText('Статистика', 'Statistics')),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _getText('Ваша статистика', 'Your statistics'),
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              _getText('Данные по всем вашим маршрутам', 'Data from all your routes'),
              style: TextStyle(color: theme.hintColor),
            ),

            SizedBox(height: 32),

            _buildStatCard(
              _getText('Маршруты', 'Routes'),
              '$_totalRoutes',
              Icons.directions_run,
              Colors.blue,
            ),
            _buildStatCard(
              _getText('Дистанция', 'Distance'),
              '${_totalDistance.toStringAsFixed(1)} km',
              Icons.linear_scale,
              Colors.green,
            ),
            _buildStatCard(
              _getText('Время', 'Duration'),
              '$_totalDuration min',
              Icons.access_time,
              Colors.orange,
            ),

            SizedBox(height: 32),

            Container(
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getText('Любимый тип активности', 'Favorite activity type'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withOpacity(0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _getActivityIcon(_favoriteActivity),
                          color: theme.colorScheme.primary,
                          size: 32,
                        ),
                      ),
                      SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _favoriteActivity,
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          if (_favoriteActivity != '—')
                            Text(
                              _getText('$_favoriteActivityCount маршрутов', '$_favoriteActivityCount routes'),
                              style: TextStyle(color: theme.hintColor),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    final theme = Theme.of(context);
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              Text(title, style: TextStyle(color: theme.hintColor)),
            ],
          ),
        ],
      ),
    );
  }

  IconData _getActivityIcon(String activity) {
    switch (activity) {
      case 'Бег': return Icons.sports;
      case 'Ходьба': return Icons.directions_walk;
      case 'Велосипед': return Icons.directions_bike;
      default: return Icons.sports;
    }
  }
}