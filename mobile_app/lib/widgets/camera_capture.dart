import 'package:flutter/material.dart';

import 'capture_result.dart';
export 'capture_result.dart';

// Conditional import: web impl on web, stub (returns null) on native.
import 'camera_capture_stub.dart'
    if (dart.library.js_interop) 'camera_capture_web.dart';

/// Opens the platform-appropriate camera capture flow.
/// Web: live webcam dialog via browser MediaStream.
/// Native: returns null (caller uses ImagePicker.camera).
Future<CaptureResult?> platformCameraCapture(BuildContext context) =>
    doCameraCapture(context);