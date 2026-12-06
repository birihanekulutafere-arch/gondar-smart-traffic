import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fine_provider.dart';
import '../../providers/road_provider.dart';
import 'my_fines_screen.dart';
import 'road_status_screen.dart';

class DriverDashboard extends StatelessWidget {
  const DriverDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final auth = context.watch<AuthProvider>();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => FineProvider()),
        ChangeNotifierProvider(create: (_) => RoadProvider()),
      ],
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Gondar Smart Traffic'),
            backgroundColor: colorScheme.primaryContainer,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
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
              ],
            ),
          ),
          body: const TabBarView(
            children: [
              MyFinesScreen(),
              RoadStatusScreen(),
            ],
          ),
        ),
      ),
    );
  }
}
