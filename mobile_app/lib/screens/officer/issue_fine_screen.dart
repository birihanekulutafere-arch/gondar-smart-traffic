import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';

class IssueFineScreen extends StatefulWidget {
  const IssueFineScreen({super.key});

  @override
  State<IssueFineScreen> createState() => _IssueFineScreenState();
}

class _IssueFineScreenState extends State<IssueFineScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _plateController;
  final _amountController = TextEditingController();
  final _latController = TextEditingController();
  final _lonController = TextEditingController();
  String? _selectedViolationType;
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  static const List<String> _violationTypes = [
    'Speeding',
    'Red_Light',
    'No_Seatbelt',
    'Wrong_Way',
    'Illegal_Parking',
    'Phone_Use',
  ];

  @override
  void initState() {
    super.initState();
    final lastPlate = context.read<AuthProvider>().lastScannedPlate ?? '';
    _plateController = TextEditingController(text: lastPlate);
  }

  @override
  void dispose() {
    _plateController.dispose();
    _amountController.dispose();
    _latController.dispose();
    _lonController.dispose();
    super.dispose();
  }

  Future<void> _submitFine() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _errorMessage = null;
      _successMessage = null;
      _isLoading = true;
    });

    try {
      final data = await ApiClient.post('/api/fines', body: {
        'plate_number': _plateController.text.trim().toUpperCase(),
        'violation_type': _selectedViolationType,
        'amount_etb': double.parse(_amountController.text),
        'gps_lat': double.parse(_latController.text),
        'gps_lon': double.parse(_lonController.text),
      });
      setState(() {
        _successMessage = 'Fine issued successfully! ID: ${data['id']}';
        _amountController.clear();
        _latController.clear();
        _lonController.clear();
        _selectedViolationType = null;
      });
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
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
        title: const Text('Issue Fine'),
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
                  // Plate Number
                  TextFormField(
                    controller: _plateController,
                    decoration: const InputDecoration(
                      labelText: 'Plate Number',
                      hintText: 'e.g. AA12345',
                      prefixIcon: Icon(Icons.credit_card),
                    ),
                    textCapitalization: TextCapitalization.characters,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Plate number is required';
                      }
                      final regex = RegExp(r'^[A-Z]{2,3}\d{5}$');
                      if (!regex.hasMatch(v.trim().toUpperCase())) {
                        return '2-3 uppercase letters followed by 5 digits (e.g. AA12345)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Violation Type
                  DropdownButtonFormField<String>(
                    value: _selectedViolationType,
                    decoration: const InputDecoration(
                      labelText: 'Violation Type',
                      prefixIcon: Icon(Icons.gavel),
                    ),
                    items: _violationTypes
                        .map((t) => DropdownMenuItem(
                            value: t, child: Text(t.replaceAll('_', ' '))))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedViolationType = v),
                    validator: (v) =>
                        v == null ? 'Please select a violation type' : null,
                  ),
                  const SizedBox(height: 16),

                  // Amount
                  TextFormField(
                    controller: _amountController,
                    decoration: const InputDecoration(
                      labelText: 'Fine Amount (ETB)',
                      prefixIcon: Icon(Icons.payments),
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Amount is required';
                      final amount = double.tryParse(v);
                      if (amount == null) return 'Enter a valid number';
                      if (amount <= 0) return 'Amount must be greater than 0';
                      if (amount > 999999.99) {
                        return 'Amount cannot exceed 999,999.99 ETB';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // GPS Coordinates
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
                            if (lat == null) return 'Invalid number';
                            if (lat < -90 || lat > 90) return '-90 to 90';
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
                            if (lon == null) return 'Invalid number';
                            if (lon < -180 || lon > 180) return '-180 to 180';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  if (_errorMessage != null)
                    _MessageCard(
                        message: _errorMessage!,
                        color: colorScheme.errorContainer,
                        textColor: colorScheme.onErrorContainer,
                        icon: Icons.error_outline,
                        iconColor: colorScheme.error),
                  if (_successMessage != null)
                    _MessageCard(
                        message: _successMessage!,
                        color: const Color(0xFF66BB6A).withOpacity(0.15),
                        textColor: const Color(0xFF2E7D32),
                        icon: Icons.check_circle,
                        iconColor: const Color(0xFF66BB6A)),

                  const SizedBox(height: 16),

                  FilledButton.icon(
                    onPressed: _isLoading ? null : _submitFine,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Icon(Icons.send),
                    label: const Text('Issue Fine'),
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

class _MessageCard extends StatelessWidget {
  final String message;
  final Color color;
  final Color textColor;
  final IconData icon;
  final Color iconColor;

  const _MessageCard({
    required this.message,
    required this.color,
    required this.textColor,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: iconColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
              child: Text(message,
                  style: TextStyle(color: textColor, fontSize: 14))),
        ],
      ),
    );
  }
}
