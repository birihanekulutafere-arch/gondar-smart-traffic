import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../providers/road_provider.dart';
import '../../services/google_maps_launcher.dart';

class RoadStatusScreen extends StatefulWidget {
  const RoadStatusScreen({super.key});

  @override
  State<RoadStatusScreen> createState() => _RoadStatusScreenState();
}

class _RoadStatusScreenState extends State<RoadStatusScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RoadProvider>().fetchRoads();
    });
  }

  Color _markerColor(String status) {
    switch (status) {
      case 'Open':
        return const Color(0xFF66BB6A);
      case 'Congested':
        return const Color(0xFFFFA726);
      case 'Closed':
      case 'Accident':
      case 'Construction':
        return const Color(0xFFEF5350);
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoadProvider>();
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      color: colorScheme.surface,
      child: Column(
        children: [
          // Map view
          Container(
            height: 300,
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colorScheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: FlutterMap(
              options: const MapOptions(
                initialCenter: LatLng(12.6030, 37.4521),
                initialZoom: 13,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.gondar.smarttraffic',
                ),
                MarkerLayer(
                  markers: provider.roads.map((road) {
                    return Marker(
                      point: LatLng(road.gpsLat, road.gpsLon),
                      width: 40,
                      height: 40,
                      child: Tooltip(
                        message: '${road.routeName}\n${road.roadStatus}',
                        child: Icon(
                          road.hasAlert
                              ? Icons.warning_amber_rounded
                              : Icons.location_pin,
                          color: _markerColor(road.roadStatus),
                          size: 36,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          // Error banner
          if (provider.errorMessage != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: colorScheme.error.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: colorScheme.error),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      provider.errorMessage!,
                      style: TextStyle(
                        color: colorScheme.onErrorContainer,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (provider.isLoading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: LinearProgressIndicator(),
            ),

          // List view
          Expanded(
            child: provider.roads.isEmpty && !provider.isLoading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_outlined,
                            size: 80, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        Text(
                          'No road data available',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                : Container(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: provider.roads.length,
                      itemBuilder: (context, index) {
                        return _RoadTile(road: provider.roads[index]);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _RoadTile extends StatelessWidget {
  final RoadInfo road;
  const _RoadTile({required this.road});

  Color _statusColor(String status) {
    switch (status) {
      case 'Open':
        return const Color(0xFF66BB6A);
      case 'Congested':
        return const Color(0xFFFFA726);
      default:
        return const Color(0xFFEF5350);
    }
  }

  Future<void> _openInMaps(BuildContext context) async {
    final mapsLauncher = GoogleMapsLauncher();
    final success = await mapsLauncher.openNavigation(
      latitude: road.gpsLat,
      longitude: road.gpsLon,
      label: road.routeName,
    );

    if (!success && context.mounted) {
      mapsLauncher.showMapsError(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(road.roadStatus);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: color.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    road.hasAlert ? Icons.warning_amber : Icons.route,
                    color: color,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        road.routeName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (road.description != null && road.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          road.description!,
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: color.withOpacity(0.5),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        road.roadStatus,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: color,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    if (road.hasAlert) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Alert',
                        style: TextStyle(
                          fontSize: 10,
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Google Maps Button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _openInMaps(context),
                icon: const Icon(Icons.map, size: 18),
                label: const Text('Open in Google Maps'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}