import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fine_provider.dart';
import '../../providers/road_provider.dart';
import '../../providers/notification_provider.dart';
import '../../services/background_sync_service.dart';
import 'my_fines_screen.dart';
import 'road_status_screen.dart';
import 'notifications_screen.dart';

class DriverDashboard extends StatefulWidget {
  const DriverDashboard({super.key});

  @override
  State<DriverDashboard> createState() => _DriverDashboardState();
}

class _DriverDashboardState extends State<DriverDashboard> {
  @override
  void initState() {
    super.initState();
    // Initialize notification service and background sync on driver login
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final notificationProvider = context.read<NotificationProvider>();
      await notificationProvider.initialize();
      notificationProvider.fetchNotifications();
      
      // Initialize background sync for closed-app notifications
      try {
        await BackgroundSyncService().initialize();
        debugPrint('Background sync initialized for driver');
      } catch (e) {
        debugPrint('Failed to initialize background sync: $e');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final auth = context.watch<AuthProvider>();
    final notificationProvider = context.watch<NotificationProvider>();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => FineProvider()),
        ChangeNotifierProvider(create: (_) => RoadProvider()),
      ],
      child: DefaultTabController(
        length: 2,  // Changed from 3 to 2 (removed Notifications tab)
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Gondar Smart Traffic'),
            backgroundColor: colorScheme.primaryContainer,
            actions: [
              // Notification bell with badge - opens full screen on tap
              Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChangeNotifierProvider.value(
                            value: notificationProvider,
                            child: const NotificationsScreen(),
                          ),
                        ),
                      );
                    },
                    tooltip: 'View All Notifications',
                  ),
                  if (notificationProvider.unreadCount > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: colorScheme.error,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          notificationProvider.unreadCount > 9
                              ? '9+'
                              : '${notificationProvider.unreadCount}',
                          style: TextStyle(
                            color: colorScheme.onError,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8, left: 8),
                child: Center(
                  child: Text(
                    auth.username ?? '',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: () => context.read<AuthProvider>().logout(),
                tooltip: 'Logout',
              ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(icon: Icon(Icons.receipt_long), text: 'My Fines'),
                Tab(icon: Icon(Icons.map), text: 'Road Status'),
                // Removed Notifications tab - notifications go to system tray
              ],
            ),
          ),
          body: const TabBarView(
            children: [
              MyFinesScreen(),
              RoadStatusScreen(),
              // Removed NotificationsScreen tab
            ],
          ),
        ),
      ),
    );
  }
}