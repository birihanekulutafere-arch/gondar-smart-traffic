import 'dart:typed_data';

/// Result of a platform camera capture: raw image bytes + MIME type.
class CaptureResult {
  final Uint8List bytes;
  final String mimeType;
  CaptureResult(this.bytes, this.mimeType);
}