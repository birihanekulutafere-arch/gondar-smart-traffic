import 'package:flutter/material.dart';

class DeepLinkRouter {
  static final DeepLinkRouter _instance = DeepLinkRouter._internal();
  factory DeepLinkRouter() => _instance;
  DeepLinkRouter._internal();

  /// Navigate to appropriate screen based on notification data
  void handleNotificationTap(
    BuildContext context,
    Map<String, dynamic> notificationData,
  ) {
    final notificationId = notificationData['notification_id'];
    final fineId = notificationData['fine_id'];
    final roadId = notificationData['road_id'];

    debugPrint('Deep linking: notification=$notificationId, fine=$fineId, road=$roadId');

    // Navigate based on linked entity
    if (fineId != null) {
      _navigateToFineDetails(context, fineId);
    } else if (roadId != null) {
      _navigateToRoadDetails(context, roadId);
    } else if (notificationId != null) {
      _navigateToNotificationList(context);
    } else {
      _navigateToNotificationList(context);
    }
  }

  void _navigateToFineDetails(BuildContext context, dynamic fineId) {
    try {
      // Navigate to fine details screen
      Navigator.pushNamed(
        context,
        '/fine-details',
        arguments: {'fine_id': fineId},
      );
    } catch (e) {
      debugPrint('Failed to navigate to fine details: $e');
      _navigateToNotificationList(context);
    }
  }

  void _navigateToRoadDetails(BuildContext context, dynamic roadId) {
    try {
      // Navigate to road details screen
      Navigator.pushNamed(
        context,
        '/road-details',
        arguments: {'road_id': roadId},
      );
    } catch (e) {
      debugPrint('Failed to navigate to road details: $e');
      _navigateToNotificationList(context);
    }
  }

  void _navigateToNotificationList(BuildContext context) {
    try {
      // Navigate to notifications list
      Navigator.pushNamed(context, '/notifications');
    } catch (e) {
      debugPrint('Failed to navigate to notifications: $e');
    }
  }
}