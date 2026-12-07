import 'package:flutter/foundation.dart' show kIsWeb;

class AppConfig {
  static const String _defaultCloudUrl = 'https://gondar-smart-traffic.onrender.com';

  static String get baseUrl {
    const ov = String.fromEnvironment('API_BASE_URL');
    if (ov.isNotEmpty) return ov;

    if (kIsWeb) {
      final h = Uri.base.host;
      if (h == 'localhost' || h == '127.0.0.1' || h.isEmpty) {
        return _defaultCloudUrl;
      }
      return _defaultCloudUrl;
    }

    return _defaultCloudUrl;
  }
}

