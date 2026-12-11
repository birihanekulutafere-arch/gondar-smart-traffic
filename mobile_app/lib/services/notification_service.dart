import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_client.dart';
import 'connectivity_monitor.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final ConnectivityMonitor _connectivityMonitor = ConnectivityMonitor();
  
  Timer? _pollingTimer;
  bool _isInitialized = false;
  Set<int> _seenNotificationIds = {};

  /// Callback when notification is tapped
  Function(Map<String, dynamic>)? onNotificationTapped;

  /// Initialize notification service
  Future<void> initialize() async {
    if (_isInitialized) return;

    // Load previously seen notification IDs
    await _loadSeenNotificationIds();

    // Initialize local notifications
    await _initializeLocalNotifications();

    // Set up connectivity monitoring
    _connectivityMonitor.onConnectivityRestored = () {
      debugPrint('Connectivity restored - syncing notifications immediately');
      syncNotifications();
    };
    _connectivityMonitor.startMonitoring();

    _isInitialized = true;
    debugPrint('NotificationService initialized');
  }

  Future<void> _loadSeenNotificationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedIds = prefs.getStringList('seen_notification_ids') ?? [];
      _seenNotificationIds = savedIds.map((id) => int.tryParse(id) ?? -1).toSet();
      _seenNotificationIds.remove(-1);
      debugPrint('Loaded ${_seenNotificationIds.length} seen notification IDs');
    } catch (e) {
      debugPrint('Failed to load seen notification IDs: $e');
    }
  }

  Future<void> _saveSeenNotificationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = _seenNotificationIds.map((id) => id.toString()).toList();
      await prefs.setStringList('seen_notification_ids', ids);
    } catch (e) {
      debugPrint('Failed to save seen notification IDs: $e');
    }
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
      final granted = await androidPlugin.requestNotificationsPermission();
      debugPrint('Android notification permission granted: $granted');
    }
  }

  void _onNotificationResponse(NotificationResponse response) {
    if (response.payload != null) {
      try {
        final data = jsonDecode(response.payload!) as Map<String, dynamic>;
        debugPrint('Notification tapped: $data');
        
        // Store for deep linking when app is ready
        onNotificationTapped?.call(data);
      } catch (e) {
        debugPrint('Failed to parse notification payload: $e');
      }
    }
  }

  /// Show local notification
  Future<void> _showLocalNotification({
    required int id,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'traffic_notifications',
      'Traffic Notifications',
      channelDescription: 'Notifications for traffic fines and road incidents',
      importance: Importance.high,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
      showWhen: true,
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

    final payload = data != null ? jsonEncode(data) : null;

    await _localNotifications.show(
      id,
      title,
      body,
      details,
      payload: payload,
    );
  }

  /// Sync notifications and show system notifications for NEW ones only
  Future<void> syncNotifications() async {
    try {
      final notifications = await ApiClient.get('/api/notifications');
      
      if (notifications is! List) return;

      // Find unread notifications
      final unreadNotifications = notifications
          .where((n) => n['read_status'] == 'Unread')
          .toList();

      if (unreadNotifications.isEmpty) {
        debugPrint('No unread notifications');
        return;
      }

      // Detect BRAND NEW notifications (never seen before)
      final currentIds = unreadNotifications
          .map((n) => n['id'] as int)
          .toSet();

      final newIds = currentIds.difference(_seenNotificationIds);

      if (newIds.isNotEmpty) {
        debugPrint('Found ${newIds.length} BRAND NEW notification(s)');

        // Show system notification for each NEW notification
        for (final notification in unreadNotifications) {
          if (newIds.contains(notification['id'])) {
            await _showSystemNotificationForItem(notification);
            _seenNotificationIds.add(notification['id'] as int);
          }
        }

        // Save updated seen IDs
        await _saveSeenNotificationIds();
      } else {
        debugPrint('No new notifications (all previously seen)');
      }
    } catch (e) {
      debugPrint('Sync failed: $e');
    }
  }

  Future<void> _showSystemNotificationForItem(
    Map<String, dynamic> notification,
  ) async {
    final notificationId = notification['id'] as int;
    final summary = notification['violation_summary'] ?? '';
    final location = notification['gondar_location'] ?? '';
    final createdAt = notification['created_at'] ?? '';
    
    // Determine notification type and title
    String title = 'Traffic Alert';
    if (summary.contains('REOPENED')) {
      title = '? Road Reopened';
    } else if (summary.contains('ACCIDENT') || 
               summary.contains('CLOSED') || 
               summary.contains('CONSTRUCTION')) {
      title = '?? Road Alert';
    } else if (notification['linked_fine_id'] != null) {
      title = '?? New Traffic Fine';
    }

    final body = '$summary\n$location';

    // Build payload for deep linking
    final payload = <String, dynamic>{
      'notification_id': notificationId,
      'created_at': createdAt,
    };
    if (notification['linked_fine_id'] != null) {
      payload['fine_id'] = notification['linked_fine_id'];
    }
    if (notification['linked_plate'] != null) {
      payload['plate_number'] = notification['linked_plate'];
    }

    await _showLocalNotification(
      id: notificationId,
      title: title,
      body: body,
      data: payload,
    );

    debugPrint('Showed system notification for ID $notificationId: $title');
  }

  /// Start polling for notifications
  void startPolling({Duration interval = const Duration(minutes: 2)}) {
    stopPolling();
    debugPrint('Starting notification polling (interval: $interval)');

    _pollingTimer = Timer.periodic(interval, (_) => syncNotifications());
    
    // Sync immediately
    syncNotifications();
  }

  /// Stop polling
  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  /// Manually fetch notifications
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
    _connectivityMonitor.dispose();
  }
}