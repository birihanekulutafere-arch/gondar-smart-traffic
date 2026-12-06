import 'package:flutter/material.dart';

import 'capture_result.dart';
import 'web_camera_dialog.dart';

/// Web implementation: opens the live webcam capture dialog.
Future<CaptureResult?> doCameraCapture(BuildContext context) async {
  final bytes = await showWebCameraCapture(context);
  if (bytes == null) return null;
  return CaptureResult(bytes, 'image/jpeg');
}