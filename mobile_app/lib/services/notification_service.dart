import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_core/firebase_core.dart';
import 'api_client.dart';

/// Handle background FCM messages
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('Background message: ${message.messageId}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _firebaseMessaging;
  Timer? _pollingTimer;
  bool _isInitialized = false;
  bool _fcmAvailable = false;

  /// Callback when notification is tapped
  Function(Map<String, dynamic>)? onNotificationTapped;

  /// Initialize notification service
  Future<void> initialize() async {
    if (_isInitialized) return;

    // Initialize local notifications
    await _initializeLocalNotifications();

    // Try to initialize Firebase (optional)
    await _initializeFirebase();

    _isInitialized = true;
    debugPrint('NotificationService initialized (FCM: $_fcmAvailable)');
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

  Future<void> _initializeFirebase() async {
    try {
      await Firebase.initializeApp();
      _firebaseMessaging = FirebaseMessaging.instance;

      // Request permission
      final settings = await _firebaseMessaging!.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        _fcmAvailable = true;

        // Get FCM token
        final token = await _firebaseMessaging!.getToken();
        if (token != null) {
          await _registerFcmToken(token);
        }

        // Listen for token refresh
        _firebaseMessaging!.onTokenRefresh.listen(_registerFcmToken);

        // Handle foreground messages
        FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

        // Handle background message handler
        FirebaseMessaging.onBackgroundMessage(
          _firebaseMessagingBackgroundHandler,
        );

        // Handle notification taps
        FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageTap);

        debugPrint('Firebase initialized with token: ${token?.substring(0, 20)}...');
      }
    } catch (e) {
      debugPrint('Firebase initialization failed: $e');
      _fcmAvailable = false;
    }
  }

  Future<void> _registerFcmToken(String token) async {
    try {
      await ApiClient.post('/api/fcm/register-token', body: {
        'fcm_token': token,
      });
      debugPrint('FCM token registered successfully');
    } catch (e) {
      debugPrint('Failed to register FCM token: $e');
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('Foreground FCM message: ${message.messageId}');

    final notification = message.notification;
    final data = message.data;

    if (notification != null) {
      _showLocalNotification(
        title: notification.title ?? 'Gondar Smart Traffic',
        body: notification.body ?? '',
        payload: jsonEncode(data),
      );
    }
  }

  void _handleMessageTap(RemoteMessage message) {
    debugPrint('Notification tapped: ${message.messageId}');
    if (onNotificationTapped != null) {
      onNotificationTapped!(message.data);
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

  /// Start polling for notifications (fallback if FCM unavailable)
  void startPolling({Duration interval = const Duration(minutes: 2)}) {
    if (_fcmAvailable) {
      debugPrint('FCM available - polling not needed');
      return;
    }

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
