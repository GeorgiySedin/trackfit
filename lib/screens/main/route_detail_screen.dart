// lib/screens/main/route_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../models/route.dart' as rm;
import 'package:shared_preferences/shared_preferences.dart';

class RouteDetailScreen extends StatefulWidget {
  final rm.RouteModel route;

  const RouteDetailScreen({Key? key, required this.route}) : super(key: key);

  @override
  _RouteDetailScreenState createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends State<RouteDetailScreen> {
  String _locale = 'ru';

  @override
  void initState() {
    super.initState();
    _loadLocale();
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

  @override
  Widget build(BuildContext context) {
    final points = widget.route.geometry.map((c) => LatLng(c[1], c[0])).toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.route.name)),
      body: Column(
        children: [
          SizedBox(
            height: 200,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: points.isNotEmpty ? points[0] : const LatLng(55.75, 37.62),
                initialZoom: 12,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.de/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.trackfit',
                ),
                if (points.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: points,
                        color: Colors.green[700]!,
                        strokeWidth: 4,
                      ),
                    ],
                  ),
              ],
            ),
          ),

          Expanded(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.route.description != null)
                    Text(
                      widget.route.description!,
                      style: TextStyle(fontSize: 16, height: 1.5),
                    ),
                  SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    children: [
                      _buildInfo(context, _getText('Активность', 'Activity'), widget.route.activityType, Icons.directions_run),
                      _buildInfo(context, _getText('Дистанция', 'Distance'), '${widget.route.distance.toStringAsFixed(1)} km', Icons.linear_scale),
                      _buildInfo(context, _getText('Время', 'Duration'), '${widget.route.duration} min', Icons.access_time),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfo(BuildContext context, String label, String value, IconData icon) {
    final color = Theme.of(context).colorScheme.primary;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          SizedBox(width: 6),
          Text('$label: $value', style: TextStyle(color: color, fontSize: 13)),
        ],
      ),
    );
  }
}