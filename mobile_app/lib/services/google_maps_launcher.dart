import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class GoogleMapsLauncher {
  static final GoogleMapsLauncher _instance = GoogleMapsLauncher._internal();
  factory GoogleMapsLauncher() => _instance;
  GoogleMapsLauncher._internal();

  /// Launch Google Maps navigation to the specified coordinates
  Future<bool> openNavigation({
    required double latitude,
    required double longitude,
    String? label,
  }) async {
    // Try google.navigation: URL scheme (opens directly in navigation mode)
    final navigationUrl = Uri.parse(
      'google.navigation:q=$latitude,$longitude',
    );

    try {
      if (await canLaunchUrl(navigationUrl)) {
        debugPrint('Launching Google Maps navigation: $navigationUrl');
        return await launchUrl(
          navigationUrl,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      debugPrint('Failed to launch google.navigation: $e');
    }

    // Fallback to geo: URL scheme
    final geoUrl = Uri.parse('geo:$latitude,$longitude?q=$latitude,$longitude');

    try {
      if (await canLaunchUrl(geoUrl)) {
        debugPrint('Launching geo: URL: $geoUrl');
        return await launchUrl(
          geoUrl,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      debugPrint('Failed to launch geo: URL: $e');
    }

    // Final fallback: Google Maps web URL
    final webUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
    );

    try {
      debugPrint('Launching Google Maps web URL: $webUrl');
      return await launchUrl(
        webUrl,
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      debugPrint('Failed to launch Google Maps web URL: $e');
      return false;
    }
  }

  /// Show error dialog if Maps launch failed
  void showMapsError(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unable to Open Maps'),
        content: const Text(
          'Could not launch Google Maps. Please ensure you have '
          'Google Maps installed or a compatible maps application.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}