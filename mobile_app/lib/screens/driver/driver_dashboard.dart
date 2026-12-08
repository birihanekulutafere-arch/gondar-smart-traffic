import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fine_provider.dart';
import '../../providers/road_provider.dart';
import '../../providers/notification_provider.dart';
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
    // Initialize notification service on driver login
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notificationProvider = context.read<NotificationProvider>();
      notificationProvider.initialize();
      notificationProvider.fetchNotifications();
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
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Gondar Smart Traffic'),
            backgroundColor: colorScheme.primaryContainer,
            actions: [
              // Notification bell with badge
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
                    tooltip: 'Notifications',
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
                Tab(icon: Icon(Icons.notifications), text: 'Notifications'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              const MyFinesScreen(),
              const RoadStatusScreen(),
              ChangeNotifierProvider.value(
                value: notificationProvider,
                child: const NotificationsScreen(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
