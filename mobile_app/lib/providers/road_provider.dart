import 'package:flutter/material.dart';
import '../services/api_client.dart';

class RoadInfo {
  final int id;
  final String routeName;
  final String roadStatus;
  final double gpsLat;
  final double gpsLon;
  final String? description;
  final bool hasAlert;
  final String lastUpdated;

  RoadInfo({
    required this.id,
    required this.routeName,
    required this.roadStatus,
    required this.gpsLat,
    required this.gpsLon,
    this.description,
    required this.hasAlert,
    required this.lastUpdated,
  });

  factory RoadInfo.fromJson(Map<String, dynamic> json) {
    return RoadInfo(
      id: json['id'] as int,
      routeName: json['route_name'] as String,
      roadStatus: json['road_status'] as String,
      gpsLat: (json['gps_lat'] as num).toDouble(),
      gpsLon: (json['gps_lon'] as num).toDouble(),
      description: json['description'] as String?,
      hasAlert: json['has_alert'] as bool? ?? false,
      lastUpdated: json['last_updated'] as String? ?? '',
    );
  }
}

class RoadProvider extends ChangeNotifier {
  List<RoadInfo> _roads = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<RoadInfo> get roads => List.unmodifiable(_roads);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> fetchRoads() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final data = await ApiClient.get('/api/roads');
      _roads = (data as List)
          .map((j) => RoadInfo.fromJson(j as Map<String, dynamic>))
          .toList();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _roads = [];
    } catch (e) {
      _errorMessage = 'An unexpected error occurred.';
      _roads = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
