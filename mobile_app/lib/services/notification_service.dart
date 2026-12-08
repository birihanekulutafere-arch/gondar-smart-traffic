import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'api_client.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  Timer? _pollingTimer;
  bool _isInitialized = false;

  /// Callback when notification is tapped
  Function(Map<String, dynamic>)? onNotificationTapped;

  /// Initialize notification service
  Future<void> initialize() async {
    if (_isInitialized) return;

    // Initialize local notifications
    await _initializeLocalNotifications();

    _isInitialized = true;
    debugPrint('NotificationService initialized (polling mode)');
  }

  Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    // Create Android notification channel
    const androidChannel = AndroidNotificationChannel(
      'traffic_notifications',
      'Traffic Notifications',
      description: 'Notifications for traffic fines and road incidents',
      importance: Importance.high,
      enableVibration: true,
      playSound: true,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(androidChannel);

    // Request Android 13+ notification permission
    await _requestNotificationPermission();
  }

  Future<void> _requestNotificationPermission() async {
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      await androidPlugin.requestNotificationsPermission();
    }
  }

  void _onNotificationResponse(NotificationResponse response) {
    if (response.payload != null && onNotificationTapped != null) {
      try {
        final data = jsonDecode(response.payload!) as Map<String, dynamic>;
        onNotificationTapped!(data);
      } catch (e) {
        debugPrint('Failed to parse notification payload: $e');
      }
    }
  }

  /// Show local notification
  Future<void> _showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'traffic_notifications',
      'Traffic Notifications',
      channelDescription: 'Notifications for traffic fines and road incidents',
      importance: Importance.high,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      details,
      payload: payload,
    );
  }

  /// Start polling for notifications
  void startPolling({Duration interval = const Duration(minutes: 2)}) {
    stopPolling();
    debugPrint('Starting notification polling (interval: $interval)');

    _pollingTimer = Timer.periodic(interval, (_) => _pollNotifications());
    
    // Poll immediately
    _pollNotifications();
  }

  /// Stop polling
  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> _pollNotifications() async {
    try {
      final notifications = await ApiClient.get('/api/notifications');
      
      if (notifications is List && notifications.isNotEmpty) {
        // Find unread notifications
        final unread = notifications.where((n) => n['read_status'] == 'Unread');
        
        if (unread.isNotEmpty) {
          debugPrint('Polled ${unread.length} unread notification(s)');
          
          // Show local notification for the most recent unread
          final latest = unread.first;
          await _showLocalNotification(
            title: 'New Traffic Notification',
            body: latest['violation_summary'] ?? '',
            payload: jsonEncode({'notification_id': latest['id']}),
          );
        }
      }
    } catch (e) {
      debugPrint('Polling failed: $e');
    }
  }

  /// Manually check for new notifications
  Future<List<Map<String, dynamic>>> fetchNotifications() async {
    try {
      final result = await ApiClient.get('/api/notifications');
      if (result is List) {
        return result.cast<Map<String, dynamic>>();
      }
      return [];
    } catch (e) {
      debugPrint('Failed to fetch notifications: $e');
      return [];
    }
  }

  /// Mark notification as read
  Future<bool> markAsRead(int notificationId) async {
    try {
      await ApiClient.post(
        '/api/notifications/$notificationId/mark-read',
      );
      return true;
    } catch (e) {
      debugPrint('Failed to mark notification as read: $e');
      return false;
    }
  }

  /// Dispose resources
  void dispose() {
    stopPolling();
  }
}