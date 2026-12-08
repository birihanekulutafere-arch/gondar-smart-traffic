import 'package:flutter/material.dart';
import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationService _service = NotificationService();
  
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = false;
  String? _error;

  List<Map<String, dynamic>> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get error => _error;
  
  int get unreadCount => _notifications
      .where((n) => n['read_status'] == 'Unread')
      .length;

  Future<void> initialize() async {
    await _service.initialize();
    
    // Set up notification tap handler
    _service.onNotificationTapped = (data) {
      debugPrint('Notification tapped: $data');
      // Refresh notifications when one is tapped
      fetchNotifications();
    };
    
    // Start polling as fallback (FCM will disable this automatically)
    _service.startPolling();
  }

  Future<void> fetchNotifications() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _notifications = await _service.fetchNotifications();
      _error = null;
    } catch (e) {
      _error = e.toString();
      debugPrint('Failed to fetch notifications: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markAsRead(int notificationId) async {
    final success = await _service.markAsRead(notificationId);
    
    if (success) {
      // Update local state
      final index = _notifications.indexWhere((n) => n['id'] == notificationId);
      if (index != -1) {
        _notifications[index]['read_status'] = 'Read';
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }
}
