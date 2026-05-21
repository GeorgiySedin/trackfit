import 'package:latlong2/latlong.dart';

class RouteModel {
  final int? id;
  final int userId;
  final String name;
  final String? description;
  final String? photoPath;                    // ← добавлено
  final List<double>? startPoint;             // ← [lon, lat]
  final List<double>? endPoint;               // ← [lon, lat]
  final List<List<double>>? geometry;         // ← [[lon, lat], ...]
  final double distance;                      // км
  final int duration;                         // минуты
  final String activityType;                  // running, walking, cycling
  final String difficulty;                    // beginner, intermediate, advanced
  final DateTime? createdAt;                  // ← DateTime вместо String

  RouteModel({
    this.id,
    required this.userId,
    required this.name,
    this.description,
    this.photoPath,
    this.startPoint,
    this.endPoint,
    this.geometry,
    required this.distance,
    required this.duration,
    required this.activityType,
    this.difficulty = 'beginner',
    this.createdAt,
  });

  Map<String, dynamic> toMap({bool forInsert = false}) {
    final data = <String, dynamic>{
      'user_id': userId,
      'name': name,
      'distance': distance,
      'duration': duration,
      'activity_type': activityType,
      'difficulty': difficulty,
    };

    if (description != null) data['description'] = description;
    if (photoPath != null) data['photo_path'] = photoPath;
    if (startPoint != null) data['start_point'] = startPoint;
    if (endPoint != null) data['end_point'] = endPoint;
    if (geometry != null) data['geometry'] = geometry;
    
    // created_at устанавливается сервером при INSERT
    if (!forInsert && createdAt != null) {
      data['created_at'] = createdAt?.toIso8601String();
    }
    
    if (id != null) data['id'] = id;
    
    return data;
  }

  factory RouteModel.fromMap(Map<String, dynamic> map) {
    // Helper для безопасного парсинга координат
    List<double>? _parsePoint(dynamic value) {
      if (value == null) return null;
      if (value is List) {
        return value.map((e) => (e as num).toDouble()).toList();
      }
      return null;
    }

    // Helper для парсинга geometry (JSONB -> List<List<double>>)
    List<List<double>>? _parseGeometry(dynamic value) {
      if (value == null) return null;
      if (value is List) {
        return value
            .where((e) => e is List)
            .map((e) => (e as List).map((c) => (c as num).toDouble()).toList())
            .toList();
      }
      return null;
    }

    return RouteModel(
      id: map['id'] as int?,
      userId: map['user_id'] as int,
      name: map['name'] as String,
      description: map['description'] as String?,
      photoPath: map['photo_path'] as String?,
      startPoint: _parsePoint(map['start_point']),
      endPoint: _parsePoint(map['end_point']),
      geometry: _parseGeometry(map['geometry']),
      distance: (map['distance'] as num).toDouble(),
      duration: map['duration'] as int,
      activityType: map['activity_type'] as String,
      difficulty: map['difficulty'] as String? ?? 'beginner',
      createdAt: map['created_at'] != null 
          ? DateTime.tryParse(map['created_at'].toString()) 
          : null,
    );
  }

  // Для отображения на карте через flutter_map
  List<LatLng> get points {
    if (geometry == null) return [];
    return geometry!
        .map((c) => LatLng(c[1], c[0])) // [lon, lat] -> LatLng(lat, lon)
        .toList();
  }
}