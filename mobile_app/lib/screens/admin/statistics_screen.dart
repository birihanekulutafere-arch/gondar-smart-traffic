import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _statistics;

  @override
  void initState() {
    super.initState();
    _loadStatistics();
  }

  Future<void> _loadStatistics() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final data = await ApiClient.get('/api/admin/statistics');
      setState(() {
        _statistics = data as Map<String, dynamic>;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('System Statistics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadStatistics,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline,
                            size: 64, color: colorScheme.error),
                        const SizedBox(height: 16),
                        Text(
                          'Failed to load statistics',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _loadStatistics,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadStatistics,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // User Statistics
                        _buildSectionTitle('Users', Icons.people),
                        const SizedBox(height: 12),
                        _buildUserStats(),
                        const SizedBox(height: 24),

                        // Fine Statistics
                        _buildSectionTitle('Traffic Fines', Icons.receipt_long),
                        const SizedBox(height: 12),
                        _buildFineStats(),
                        const SizedBox(height: 24),

                        // Revenue Statistics
                        _buildSectionTitle('Revenue', Icons.attach_money),
                        const SizedBox(height: 12),
                        _buildRevenueStats(),
                        const SizedBox(height: 24),

                        // Violation Distribution
                        _buildSectionTitle(
                            'Violation Distribution', Icons.pie_chart),
                        const SizedBox(height: 12),
                        _buildViolationStats(),
                        const SizedBox(height: 24),

                        // Road Statistics
                        _buildSectionTitle('Road Status', Icons.traffic),
                        const SizedBox(height: 12),
                        _buildRoadStats(),
                        const SizedBox(height: 24),

                        // Notification Statistics
                        _buildSectionTitle('Notifications', Icons.notifications),
                        const SizedBox(height: 12),
                        _buildNotificationStats(),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 24, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
      ],
    );
  }

  Widget _buildUserStats() {
    final users = _statistics?['users'] as Map<String, dynamic>?;
    if (users == null) return const SizedBox.shrink();

    final byRole = users['by_role'] as Map<String, dynamic>?;
    final total = users['total'] ?? 0;
    final recent = users['recent_registrations'] ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildStatRow('Total Users', total.toString(),
                Colors.blue, Icons.people),
            const Divider(height: 24),
            _buildStatRow('Drivers', byRole?['drivers']?.toString() ?? '0',
                Colors.green, Icons.directions_car),
            _buildStatRow('Officers', byRole?['officers']?.toString() ?? '0',
                Colors.orange, Icons.local_police),
            _buildStatRow('Admins', byRole?['admins']?.toString() ?? '0',
                Colors.purple, Icons.admin_panel_settings),
            const Divider(height: 24),
            _buildStatRow('Recent (7 days)', recent.toString(),
                Colors.teal, Icons.fiber_new),
          ],
        ),
      ),
    );
  }

  Widget _buildFineStats() {
    final fines = _statistics?['fines'] as Map<String, dynamic>?;
    if (fines == null) return const SizedBox.shrink();

    final total = fines['total'] ?? 0;
    final paid = fines['paid'] ?? 0;
    final unpaid = fines['unpaid'] ?? 0;
    final paymentRate = fines['payment_rate'] ?? 0.0;
    final recent = fines['recent_issued'] ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildStatRow('Total Fines', total.toString(),
                Colors.red, Icons.receipt),
            const Divider(height: 24),
            _buildStatRow('Paid', paid.toString(),
                Colors.green, Icons.check_circle),
            _buildStatRow('Unpaid', unpaid.toString(),
                Colors.orange, Icons.pending),
            _buildStatRow('Payment Rate', '$paymentRate%',
                Colors.blue, Icons.bar_chart),
            const Divider(height: 24),
            _buildStatRow('Recent (7 days)', recent.toString(),
                Colors.teal, Icons.fiber_new),
          ],
        ),
      ),
    );
  }

  Widget _buildRevenueStats() {
    final revenue = _statistics?['revenue'] as Map<String, dynamic>?;
    if (revenue == null) return const SizedBox.shrink();

    final total = revenue['total_collected'] ?? 0.0;
    final pending = revenue['pending'] ?? 0.0;
    final monthly = revenue['monthly'] ?? 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildStatRow('Total Collected', '${total.toStringAsFixed(2)} ETB',
                Colors.green, Icons.money),
            _buildStatRow('Pending', '${pending.toStringAsFixed(2)} ETB',
                Colors.orange, Icons.pending_actions),
            _buildStatRow('Last 30 Days', '${monthly.toStringAsFixed(2)} ETB',
                Colors.blue, Icons.calendar_month),
          ],
        ),
      ),
    );
  }

  Widget _buildViolationStats() {
    final violations = _statistics?['violations'] as Map<String, dynamic>?;
    if (violations == null || violations.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'No violation data available',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: violations.entries.map((entry) {
            final type = entry.key.replaceAll('_', ' ');
            final count = entry.value;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(type, style: Theme.of(context).textTheme.bodyLarge),
                  Text(
                    count.toString(),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildRoadStats() {
    final roads = _statistics?['roads'] as Map<String, dynamic>?;
    if (roads == null) return const SizedBox.shrink();

    final total = roads['total'] ?? 0;
    final byStatus = roads['by_status'] as Map<String, dynamic>?;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildStatRow('Total Roads', total.toString(),
                Colors.grey, Icons.map),
            if (byStatus != null && byStatus.isNotEmpty) ...[
              const Divider(height: 24),
              ...byStatus.entries.map((entry) {
                final status = entry.key;
                final count = entry.value;
                Color color = Colors.grey;
                if (status == 'Open') color = Colors.green;
                if (status == 'Congested') color = Colors.orange;
                if (status == 'Closed') color = Colors.red;
                if (status == 'Accident') color = Colors.red[900]!;
                if (status == 'Construction') color = Colors.amber;

                return _buildStatRow(status, count.toString(), color, Icons.place);
              }).toList(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationStats() {
    final notifications = _statistics?['notifications'] as Map<String, dynamic>?;
    if (notifications == null) return const SizedBox.shrink();

    final total = notifications['total'] ?? 0;
    final unread = notifications['unread'] ?? 0;
    final readRate = notifications['read_rate'] ?? 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildStatRow('Total Sent', total.toString(),
                Colors.blue, Icons.send),
            _buildStatRow('Unread', unread.toString(),
                Colors.red, Icons.mark_email_unread),
            _buildStatRow('Read Rate', '$readRate%',
                Colors.green, Icons.check_circle),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value, Color color, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}