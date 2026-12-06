import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';
import '../../widgets/camera_capture.dart';

class ScanPlateScreen extends StatefulWidget {
  const ScanPlateScreen({super.key});
  @override
  State<ScanPlateScreen> createState() => _ScanPlateScreenState();
}

class _ScanPlateScreenState extends State<ScanPlateScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;
  String? _plateCandidate;
  double? _confidence;
  String? _errorMessage;
  Uint8List? _imageBytes;

  Future<void> _onCameraPressed() async {
    setState(() {
      _errorMessage = null;
      _plateCandidate = null;
      _confidence = null;
    });

    if (kIsWeb) {
      final result = await platformCameraCapture(context);
      if (result == null) return;
      await _processBytes(result.bytes, result.mimeType);
    } else {
      await _pickFromSource(ImageSource.camera);
    }
  }

  Future<void> _onGalleryPressed() async {
    setState(() {
      _errorMessage = null;
      _plateCandidate = null;
      _confidence = null;
    });
    await _pickFromSource(ImageSource.gallery);
  }

  Future<void> _pickFromSource(ImageSource source) async {
    XFile? image;
    try {
      image = await _picker.pickImage(source: source, imageQuality: 90);
    } catch (_) {
      setState(() =>
          _errorMessage = 'Camera/gallery is inaccessible on this device.');
      return;
    }
    if (image == null) return;

    Uint8List bytes;
    try {
      bytes = await image.readAsBytes();
    } catch (e) {
      setState(() => _errorMessage = 'Could not read image: ${e.toString()}');
      return;
    }

    await _processBytes(bytes, _detectMime(bytes));
  }

  Future<void> _processBytes(Uint8List bytes, String mimeType) async {
    setState(() {
      _isLoading = true;
      _imageBytes = bytes;
    });

    final ext = mimeType == 'image/png' ? 'png' : 'jpg';

    try {
      final data = await ApiClient.postMultipartBytes(
        '/api/scan-plate',
        bytes,
        'plate_scan.$ext',
        'file',
        mimeType: mimeType,
      );
      final plate = (data['plate_candidate'] as String?) ?? '';
      final confidence = (data['confidence'] as num?)?.toDouble() ?? 0.0;
      setState(() {
        _plateCandidate = plate;
        _confidence = confidence;
      });
      if (plate.isNotEmpty && mounted) {
        context.read<AuthProvider>().setLastScanResult(plate, confidence);
      }
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() =>
          _errorMessage = 'An unexpected error occurred: ${e.toString()}');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  String _detectMime(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
      return 'image/jpeg';
    }
    return 'image/jpeg';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: const Text('Scan Plate'),
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Image preview
                Container(
                  height: 240,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colorScheme.outlineVariant, width: 1),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _imageBytes != null
                      ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                      : _placeholder(colorScheme),
                ),
                const SizedBox(height: 20),

                // Action buttons
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isLoading ? null : _onCameraPressed,
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Camera'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isLoading ? null : _onGalleryPressed,
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Gallery'),
                    ),
                  ),
                ]),
                const SizedBox(height: 24),

                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  ),

                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colorScheme.error.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(children: [
                      Icon(Icons.error_outline, color: colorScheme.error, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(_errorMessage!,
                              style: TextStyle(
                                  color: colorScheme.onErrorContainer, fontSize: 14))),
                    ]),
                  ),

                if (_plateCandidate != null) ...[
                  const SizedBox(height: 8),
                  Card(
                    elevation: 0,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colorScheme.secondary.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Scan Result',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 16),
                          Row(children: [
                            Icon(Icons.credit_card, color: colorScheme.secondary),
                            const SizedBox(width: 10),
                            const Text('Plate: ',
                                style: TextStyle(fontWeight: FontWeight.w600)),
                            Expanded(
                              child: Text(
                                _plateCandidate!.isEmpty
                                    ? 'Not detected'
                                    : _plateCandidate!,
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ]),
                          const SizedBox(height: 10),
                          Row(children: [
                            Icon(Icons.percent, color: colorScheme.secondary),
                            const SizedBox(width: 10),
                            const Text('Confidence: ',
                                style: TextStyle(fontWeight: FontWeight.w600)),
                            Text(
                              '${((_confidence ?? 0) * 100).toStringAsFixed(1)}%',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ]),
                        ],
                      ),
                    ),
                  ),
                  if (_plateCandidate!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF66BB6A),
                      ),
                      icon: const Icon(Icons.check),
                      label: const Text('Use This Plate & Issue Fine'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeholder(ColorScheme cs) {
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.camera_alt, size: 72, color: cs.onSurfaceVariant.withOpacity(0.4)),
          const SizedBox(height: 12),
          Text('No image selected',
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 16,
              )),
          const SizedBox(height: 6),
          Text('Tap a button above to capture or select',
              style: TextStyle(
                color: cs.onSurfaceVariant.withOpacity(0.7),
                fontSize: 13,
              )),
        ],
      ),
    );
  }
}
