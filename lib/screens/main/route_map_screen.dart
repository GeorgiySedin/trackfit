import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../models/route.dart' as rm;

class RouteMapScreen extends StatelessWidget {
  final rm.RouteModel route;

  const RouteMapScreen({super.key, required this.route});

  @override
  Widget build(BuildContext context) {
    // ✅ Безопасный парсинг геометрии
    final points = route.geometry?.map((c) => LatLng(c[1], c[0])).toList() ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(route.name),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: FlutterMap(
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
                  strokeWidth: 5,
                ),
              ],
            ),
        ],
      ),
    );
  }
}