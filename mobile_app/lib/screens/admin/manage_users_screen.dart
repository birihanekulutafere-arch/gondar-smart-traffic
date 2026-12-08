import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';

class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _users = [];
  String? _roleFilter;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers({String? roleFilter}) async {
    setState(() {
      _isLoading = true;
      _error = null;
      _roleFilter = roleFilter;
    });

    try {
      final url = roleFilter != null
          ? '/api/admin/users?role=$roleFilter'
          : '/api/admin/users';
      final data = await ApiClient.get(url);
      setState(() {
        _users = (data as List).cast<Map<String, dynamic>>();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _changeUserRole(int userId, String currentRole) async {
    final roles = ['Driver', 'Officer', 'Admin'];
    final selectedRole = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change User Role'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: roles.map((role) {
            return RadioListTile<String>(
              title: Text(role),
              value: role,
              groupValue: currentRole,
              onChanged: (value) => Navigator.pop(context, value),
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (selectedRole == null || selectedRole == currentRole) return;

    try {
      await ApiClient.put('/api/admin/users/$userId/role', body: {
        'role': selectedRole,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('User role updated to $selectedRole')),
        );
        _loadUsers(roleFilter: _roleFilter);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update role: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteUser(int userId, String username) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete User'),
        content: Text('Are you sure you want to delete user "$username"? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiClient.delete('/api/admin/users/$userId');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User deleted successfully')),
        );
        _loadUsers(roleFilter: _roleFilter);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete user: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Users'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.filter_list),
            tooltip: 'Filter by role',
            onSelected: (role) {
              if (role == 'All') {
                _loadUsers();
              } else {
                _loadUsers(roleFilter: role);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'All', child: Text('All Users')),
              const PopupMenuItem(value: 'Driver', child: Text('Drivers Only')),
              const PopupMenuItem(value: 'Officer', child: Text('Officers Only')),
              const PopupMenuItem(value: 'Admin', child: Text('Admins Only')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => _loadUsers(roleFilter: _roleFilter),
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
                          'Failed to load users',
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
                          onPressed: () => _loadUsers(roleFilter: _roleFilter),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _users.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_outline,
                              size: 64, color: colorScheme.onSurfaceVariant),
                          const SizedBox(height: 16),
                          Text(
                            'No users found',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => _loadUsers(roleFilter: _roleFilter),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16.0),
                        itemCount: _users.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16.0),
                              child: Text(
                                _roleFilter != null
                                    ? '$_roleFilter Users (${_users.length})'
                                    : 'All Users (${_users.length})',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            );
                          }

                          final user = _users[index - 1];
                          return _buildUserCard(user);
                        },
                      ),
                    ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
    final userId = user['id'] as int;
    final username = user['username'] as String;
    final role = user['role'] as String;
    final plateNumber = user['plate_number'] as String?;
    final fullName = user['full_name'] as String?;
    final badgeNumber = user['badge_number'] as String?;
    final station = user['station'] as String?;
    final createdAt = user['created_at'] as String?;

    final isBirihanekulu = username == 'birihanekulu';
    final colorScheme = Theme.of(context).colorScheme;

    Color roleColor = Colors.grey;
    IconData roleIcon = Icons.person;

    if (role == 'Driver') {
      roleColor = Colors.green;
      roleIcon = Icons.directions_car;
    } else if (role == 'Officer') {
      roleColor = Colors.orange;
      roleIcon = Icons.local_police;
    } else if (role == 'Admin') {
      roleColor = Colors.purple;
      roleIcon = Icons.admin_panel_settings;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12.0),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: roleColor.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(roleIcon, color: roleColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            username,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          if (isBirihanekulu) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.amber.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'SUPER ADMIN',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.amber,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: roleColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          role,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: roleColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isBirihanekulu) ...[
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => _changeUserRole(userId, role),
                    tooltip: 'Change Role',
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _deleteUser(userId, username),
                    tooltip: 'Delete User',
                  ),
                ],
              ],
            ),
            if (fullName != null || plateNumber != null || badgeNumber != null) ...[
              const Divider(height: 24),
              if (fullName != null)
                _buildInfoRow(Icons.person, 'Name', fullName),
              if (plateNumber != null)
                _buildInfoRow(Icons.local_shipping, 'Plate', plateNumber),
              if (badgeNumber != null)
                _buildInfoRow(Icons.badge, 'Badge', badgeNumber),
              if (station != null)
                _buildInfoRow(Icons.location_on, 'Station', station),
            ],
            if (createdAt != null) ...[
              const SizedBox(height: 8),
              Text(
                'Joined: ${_formatDate(createdAt)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _formatDate(String isoDate) {
    try {
      final date = DateTime.parse(isoDate);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return isoDate;
    }
  }
}