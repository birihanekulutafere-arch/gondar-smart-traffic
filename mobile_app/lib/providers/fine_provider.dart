import 'package:flutter/material.dart';
import '../services/api_client.dart';

class Fine {
  final int id;
  final String plateNumber;
  final String violationType;
  final double amountEtb;
  final String issuedAt;
  String paymentStatus;
  final double gpsLat;
  final double gpsLon;

  Fine({
    required this.id,
    required this.plateNumber,
    required this.violationType,
    required this.amountEtb,
    required this.issuedAt,
    required this.paymentStatus,
    required this.gpsLat,
    required this.gpsLon,
  });

  factory Fine.fromJson(Map<String, dynamic> json) => Fine(
        id:            json['id'] as int,
        plateNumber:   json['plate_number'] as String,
        violationType: json['violation_type'] as String,
        amountEtb:     (json['amount_etb'] as num).toDouble(),
        issuedAt:      json['issued_at'] as String,
        paymentStatus: json['payment_status'] as String,
        gpsLat:        (json['gps_lat'] as num).toDouble(),
        gpsLon:        (json['gps_lon'] as num).toDouble(),
      );
}

class FineProvider extends ChangeNotifier {
  List<Fine> _fines = [];
  bool _isLoading = false;
  String? _errorMessage;
  // true once the user has triggered at least one search/fetch
  bool _hasFetched = false;

  List<Fine> get fines        => List.unmodifiable(_fines);
  bool        get isLoading   => _isLoading;
  String?     get errorMessage => _errorMessage;
  bool        get hasFetched  => _hasFetched;

  /// Fetch fines filtered by [plateNumber] (required for Drivers).
  Future<void> fetchFines(String plateNumber) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final data = await ApiClient.get(
          '/api/fines?plate_number=${Uri.encodeComponent(plateNumber)}');
      _fines = (data as List)
          .map((j) => Fine.fromJson(j as Map<String, dynamic>))
          .toList();
      _hasFetched = true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fines = [];
    } catch (_) {
      _errorMessage = 'An unexpected error occurred.';
      _fines = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Fetch all fines without a plate filter (Officer / Admin only).
  Future<void> fetchAllFines() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final data = await ApiClient.get('/api/fines');
      _fines = (data as List)
          .map((j) => Fine.fromJson(j as Map<String, dynamic>))
          .toList();
      _hasFetched = true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fines = [];
    } catch (_) {
      _errorMessage = 'An unexpected error occurred.';
      _fines = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> payFine(int fineId) async {
    final data = await ApiClient.post('/api/fines/${fineId}/pay');
    final idx = _fines.indexWhere((f) => f.id == fineId);
    if (idx != -1) {
      _fines[idx].paymentStatus = data['payment_status'] as String;
      notifyListeners();
    }
  }

  void clear() {
    _fines = [];
    _errorMessage = null;
    _hasFetched = false;
    notifyListeners();
  }
}