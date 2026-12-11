import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/gps_service.dart';

class ReportRoadScreen extends StatefulWidget {
  const ReportRoadScreen({super.key});

  @override
  State<ReportRoadScreen> createState() => _ReportRoadScreenState();
}

class _ReportRoadScreenState extends State<ReportRoadScreen> {
  final _formKey = GlobalKey<FormState>();
  final _routeController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _latController = TextEditingController();
  final _lonController = TextEditingController();
  final _gpsService = GPSService();
  String? _selectedRoadStatus;
  bool _isLoading = false;
  bool _isCapturingGPS = false;
  String? _errorMessage;
  String? _successMessage;

  static const List<String> _roadStatuses = [
    'Open',
    'Congested',
    'Closed',
    'Accident',
    'Construction',
  ];

  static const List<String> _gondarRoutes = [
    'Piassa-Arada',
    'Maraki-UoG',
    'Azezo-Airport',
    'Fasil Ghebbi area',
  ];

  @override
  void dispose() {
    _routeController.dispose();
    _descriptionController.dispose();
    _latController.dispose();
    _lonController.dispose();
    super.dispose();
  }

  Future<void> _captureCurrentLocation() async {
    setState(() {
      _isCapturingGPS = true;
      _errorMessage = null;
    });

    try {
      final position = await _gpsService.getCurrentLocation();
      
      if (position != null && mounted) {
        setState(() {
          _latController.text = position.latitude.toStringAsFixed(6);
          _lonController.text = position.longitude.toStringAsFixed(6);
          _isCapturingGPS = false;
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Location captured: ${_gpsService.formatCoordinates(position.latitude, position.longitude)}'
              ),
              backgroundColor: const Color(0xFF66BB6A),
            ),
          );
        }
      } else if (mounted) {
        setState(() => _isCapturingGPS = false);
        _gpsService.showGPSError(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCapturingGPS = false);
        _gpsService.showGPSError(context, message: 'Failed to get location: $e');
      }
    }
  }

  Future<void> _submitReport() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _errorMessage = null;
      _successMessage = null;
      _isLoading = true;
    });

    try {
      final body = <String, dynamic>{
        'route_name': _routeController.text.trim(),
        'road_status': _selectedRoadStatus,
        'gps_lat': double.parse(_latController.text),
        'gps_lon': double.parse(_lonController.text),
      };
      if (_descriptionController.text.trim().isNotEmpty) {
        body['description'] = _descriptionController.text.trim();
      }

      final data = await ApiClient.post('/api/roads', body: body);
      setState(() {
        _successMessage =
            'Road status reported! Record ID: ${data['id']}';
        _descriptionController.clear();
      });
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = 'An unexpected error occurred.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: const Text('Report Road Incident'),
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Quick-select Gondar routes
                  Text(
                    'Common Gondar Routes',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _gondarRoutes.map((route) {
                      return ActionChip(
                        label: Text(route),
                        onPressed: () =>
                            setState(() => _routeController.text = route),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // Route name
                  TextFormField(
                    controller: _routeController,
                    decoration: const InputDecoration(
                      labelText: 'Route Name',
                      hintText: 'e.g. Piassa-Arada',
                      prefixIcon: Icon(Icons.route),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Route name is required' : null,
                  ),
                  const SizedBox(height: 16),

                  // Road Status
                  DropdownButtonFormField<String>(
                    value: _selectedRoadStatus,
                    decoration: const InputDecoration(
                      labelText: 'Road Status',
                      prefixIcon: Icon(Icons.traffic),
                    ),
                    items: _roadStatuses
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedRoadStatus = v),
                    validator: (v) =>
                        v == null ? 'Please select a road status' : null,
                  ),
                  const SizedBox(height: 16),

                  // GPS Coordinates with Capture Button
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _latController,
                          decoration: const InputDecoration(
                            labelText: 'Latitude',
                            hintText: '12.6030',
                            prefixIcon: Icon(Icons.location_on),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Required';
                            final lat = double.tryParse(v);
                            if (lat == null) return 'Invalid';
                            if (lat < -90 || lat > 90) return 'Out of range';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _lonController,
                          decoration: const InputDecoration(
                            labelText: 'Longitude',
                            hintText: '37.4521',
                            prefixIcon: Icon(Icons.location_on),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Required';
                            final lon = double.tryParse(v);
                            if (lon == null) return 'Invalid';
                            if (lon < -180 || lon > 180) return 'Out of range';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  
                  // Capture GPS Button
                  OutlinedButton.icon(
                    onPressed: _isCapturingGPS ? null : _captureCurrentLocation,
                    icon: _isCapturingGPS
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location),
                    label: Text(_isCapturingGPS ? 'Getting location...' : 'Use Current GPS Location'),
                  ),
                  const SizedBox(height: 16),

                  // Description (optional, max 500 chars)
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                      hintText: 'Additional details about the incident...',
                      prefixIcon: Icon(Icons.notes),
                      alignLabelWithHint: true,
                    ),
                    maxLines: 3,
                    maxLength: 500,
                    validator: (v) {
                      if (v != null && v.length > 500) {
                        return 'Description cannot exceed 500 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Error / Success messages
                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 12),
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
                          Icon(Icons.error_outline, color: colorScheme.error, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(_errorMessage!,
                                style: TextStyle(
                                    color: colorScheme.onErrorContainer, fontSize: 14)),
                          ),
                        ],
                      ),
                    ),
                  if (_successMessage != null)
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF66BB6A).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF66BB6A).withOpacity(0.5),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle,
                              color: Color(0xFF66BB6A), size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(_successMessage!,
                                style: const TextStyle(
                                    color: Color(0xFF2E7D32), fontSize: 14)),
                          ),
                        ],
                      ),
                    ),

                  FilledButton.icon(
                    onPressed: _isLoading ? null : _submitReport,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Icon(Icons.report),
                    label: const Text('Submit Report'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}