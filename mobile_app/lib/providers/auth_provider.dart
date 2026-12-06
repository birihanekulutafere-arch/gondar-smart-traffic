import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_client.dart';

class AuthProvider extends ChangeNotifier {
  String? _token;
  String? _role;
  String? _username;
  int? _userId;
  String? _plateNumber;
  String? _lastScannedPlate;
  double? _lastScannedConfidence;
  bool _isLoading = false;

  String? get token => _token;
  String? get role => _role;
  String? get username => _username;
  int? get userId => _userId;
  String? get plateNumber => _plateNumber;
  String? get lastScannedPlate => _lastScannedPlate;
  double? get lastScannedConfidence => _lastScannedConfidence;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _token != null;
  bool get isDriver => _role == 'Driver';

  void setLastScanResult(String plate, double confidence) {
    _lastScannedPlate = plate;
    _lastScannedConfidence = confidence;
    notifyListeners();
  }

  /// Decode the plate_number claim directly from the JWT payload.
  /// Used as a fallback when SharedPreferences does not have auth_plate
  /// (e.g. the token was saved before that key was introduced).
  static String? _plateFromJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      var payload = parts[1];
      // Base-64 padding
      payload += '=' * ((4 - payload.length % 4) % 4);
      final decoded = utf8.decode(base64Url.decode(payload));
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      final p = map['plate_number'];
      return (p != null && p.toString().isNotEmpty) ? p.toString() : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> login(String username, String password) async {
    _isLoading = true;
    notifyListeners();
    try {
      final data = await ApiClient.post('/api/auth/login', body: {
        'username': username,
        'password': password,
      });
      _token       = data['access_token'] as String;
      _role        = data['role'] as String;
      _username    = data['username'] as String;
      _userId      = data['user_id'] as int;
      _plateNumber = data['plate_number'] as String?;

      ApiClient.setToken(_token!);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token',    _token!);
      await prefs.setString('auth_role',     _role!);
      await prefs.setString('auth_username', _username!);
      await prefs.setInt   ('auth_user_id',  _userId!);
      if (_plateNumber != null) {
        await prefs.setString('auth_plate', _plateNumber!);
      } else {
        await prefs.remove('auth_plate');
      }
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _token = null; _role = null; _username = null;
    _userId = null; _plateNumber = null;
    _lastScannedPlate = null; _lastScannedConfidence = null;
    ApiClient.clearToken();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('auth_role');
    await prefs.remove('auth_username');
    await prefs.remove('auth_user_id');
    await prefs.remove('auth_plate');
    notifyListeners();
  }

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString('auth_token');
    if (savedToken == null) return;

    _token    = savedToken;
    _role     = prefs.getString('auth_role');
    _username = prefs.getString('auth_username');
    _userId   = prefs.getInt('auth_user_id');

    // Prefer the persisted plate; fall back to decoding it from the JWT
    // so a page-reload with a cached token still surfaces the correct plate.
    _plateNumber = prefs.getString('auth_plate') ?? _plateFromJwt(savedToken);

    // Backfill prefs so future restores are instant
    if (_plateNumber != null && prefs.getString('auth_plate') == null) {
      await prefs.setString('auth_plate', _plateNumber!);
    }

    ApiClient.setToken(savedToken);
    notifyListeners();
  }
}