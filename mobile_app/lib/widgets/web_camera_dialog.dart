// Web-only camera capture — pure HTML overlay.
// No Flutter widgets for the video surface; the overlay sits at z-index:999999
// above Flutter's WebGL canvas so Chrome composites the video normally.

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:web/web.dart' as web;

Future<Uint8List?> showWebCameraCapture(BuildContext context) {
  final c = Completer<Uint8List?>();
  _buildOverlay(c);
  return c.future;
}

// ─────────────────────────────────────────────────────────────────────────────

void _buildOverlay(Completer<Uint8List?> completer) {
  web.MediaStream? _stream;
  web.HTMLVideoElement? _video;

  // ── finish: stop stream, remove overlay, resolve completer ───────────────
  void finish(Uint8List? result) {
    if (completer.isCompleted) return;
    final s = _stream;
    if (s != null) {
      for (final t in s.getTracks().toDart) { t.stop(); }
    }
    _video?.remove();
    web.document.getElementById('_gst_overlay')?.remove();
    completer.complete(result);
  }

  // ── overlay backdrop ──────────────────────────────────────────────────────
  final overlay = web.HTMLDivElement()..id = '_gst_overlay';
  overlay.style
    ..position = 'fixed'
    ..inset = '0'
    ..zIndex = '2147483647'   // INT_MAX — guaranteed above everything
    ..display = 'flex'
    ..alignItems = 'center'
    ..justifyContent = 'center'
    ..backgroundColor = 'rgba(0,0,0,.8)';

  // ── card ──────────────────────────────────────────────────────────────────
  final card = web.HTMLDivElement();
  card.style
    ..background = '#fff'
    ..borderRadius = '14px'
    ..padding = '16px'
    ..maxWidth = '540px'
    ..width = '95vw'
    ..boxSizing = 'border-box'
    ..fontFamily = 'Roboto,Arial,sans-serif'
    ..display = 'flex'
    ..flexDirection = 'column'
    ..gap = '10px';

  // ── title bar ─────────────────────────────────────────────────────────────
  final title = web.HTMLDivElement();
  title.style..display='flex'..alignItems='center'..justifyContent='space-between';
  title.innerHTML = '<b style="font-size:15px;">&#128247; Capture Plate</b>'.toJS;
  final xBtn = _btn('&#10005;', '#555', 'transparent', 'none');
  xBtn.onclick = ((web.MouseEvent _) => finish(null)).toJS;
  title.append(xBtn);
  card.append(title);

  final hr = web.HTMLHRElement();
  hr.style.margin = '0';
  card.append(hr);

  // ── status line (shows errors + diagnostics) ───────────────────────────
  final status = web.HTMLDivElement();
  status.style
    ..fontSize = '13px'..color = '#555'..textAlign = 'center'..minHeight = '20px';
  status.innerHTML = 'Requesting camera&hellip;'.toJS;
  card.append(status);

  // ── video element ──────────────────────────────────────────────────────
  // IMPORTANT: video starts with display:none and is revealed after the
  // stream is confirmed live. Chrome requires the element to be in the DOM
  // with a non-zero rendered size BEFORE srcObject is assigned for the
  // compositor to allocate a decoding surface.
  // We work around this by inserting a 1x1 visible placeholder, then
  // resizing once the stream is active.
  final video = web.HTMLVideoElement()
    ..autoplay = true
    ..muted = true
    ..setAttribute('playsinline', 'true')
    ..setAttribute('webkit-playsinline', 'true')
    ..setAttribute('crossorigin', 'anonymous');
  video.style
    ..display = 'block'       // ALWAYS visible — never none
    ..width = '100%'
    ..height = '1px'          // 1 px placeholder (compositor still allocates surface)
    ..backgroundColor = '#111'
    ..borderRadius = '8px'
    ..objectFit = 'cover';
  card.append(video);
  _video = video;

  // ── hint ──────────────────────────────────────────────────────────────
  final hint = web.HTMLParagraphElement();
  hint.style..margin='0'..fontSize='11px'..color='#999'..textAlign='center';
  hint.innerHTML = 'Point camera at the licence plate, then tap Capture.'.toJS;
  card.append(hint);

  // ── buttons ───────────────────────────────────────────────────────────
  final btnRow = web.HTMLDivElement();
  btnRow.style..display='flex'..gap='10px';

  final capBtn = _btn('&#128247; Capture Photo', '#fff', '#1a56a0', 'none');
  capBtn.style.flex = '1';
  capBtn.disabled = true;

  final galBtn = _btn('&#128444; Gallery', '#333', '#fff', '1px solid #ccc');
  galBtn.style.padding = '11px 14px';

  btnRow.append(capBtn);
  btnRow.append(galBtn);
  card.append(btnRow);
  overlay.append(card);
  web.document.body?.append(overlay);

  // ── gallery fallback ──────────────────────────────────────────────────
  galBtn.onclick = ((web.MouseEvent _) async {
    finish(null);
    final f = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (f != null && !completer.isCompleted) {
      completer.complete(await f.readAsBytes());
    } else if (!completer.isCompleted) {
      completer.complete(null);
    }
  }).toJS;

  // ── capture ──────────────────────────────────────────────────────────
  capBtn.onclick = ((web.MouseEvent _) {
    final v = _video;
    if (v == null) return;
    final w = v.videoWidth;
    final h = v.videoHeight;
    if (w == 0 || h == 0) {
      status.innerHTML =
          'Video not ready (${w}x${h}, readyState=${v.readyState}). Tap again.'.toJS;
      return;
    }
    capBtn.disabled = true;
    capBtn.innerHTML = 'Capturing&hellip;'.toJS;

    // Draw to an OFF-SCREEN canvas (never attached to DOM — avoids taint)
    final canvas = web.HTMLCanvasElement()..width = w..height = h;
    final ctx = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
    ctx.drawImage(v as web.CanvasImageSource, 0, 0,
        w.toDouble(), h.toDouble());

    final url = canvas.toDataURL('image/jpeg', 0.92.toJS);
    const pre = 'data:image/jpeg;base64,';
    if (!url.startsWith(pre) || url.length < 500) {
      status.innerHTML =
          'Canvas snapshot empty (len=${url.length}) '
          '&mdash; readyState=${v.readyState} ${w}x${h}. '
          'Try again or use Gallery.'.toJS;
      capBtn.disabled = false;
      capBtn.innerHTML = '&#128247; Capture Photo'.toJS;
      return;
    }
    final bytes = _b64Decode(url.substring(pre.length));
    _showPreview(card, status, btnRow, bytes, finish,
        capBtn, hint, _video!);
  }).toJS;

  // ── acquire stream ───────────────────────────────────────────────────
  _acquire(video, status, capBtn, (web.MediaStream s) => _stream = s, finish);
}

// ── _acquire: get stream, attach to video, wait for first frame ───────────

Future<void> _acquire(
  web.HTMLVideoElement video,
  web.HTMLDivElement status,
  web.HTMLButtonElement capBtn,
  void Function(web.MediaStream) onStream,
  void Function(Uint8List?) finish,
) async {
  try {
    // On Windows HP laptops, facingMode is unreliable.
    // Try plain `video: true` first (picks default/only device).
    web.MediaStream s;
    try {
      s = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(
            video: true.toJS,
            audio: false.toJS,
          ))
          .toDart;
    } catch (e1) {
      // Last resort: request any video
      s = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(
            video: {'width': 640, 'height': 480}.jsify() as JSAny,
            audio: false.toJS,
          ))
          .toDart;
    }
    onStream(s);

    // Show track info in the status bar for diagnostics
    final tracks = s.getTracks().toDart;
    final label = tracks.isNotEmpty ? tracks[0].label : 'unknown';
    status.innerHTML = 'Stream: $label &mdash; initialising&hellip;'.toJS;

    // CRITICAL: set srcObject AFTER the video element is in the DOM
    // (it was appended to card, which is in document, so this is safe)
    video.srcObject = s;

    // Explicit play() — required on some Chrome versions
    await video.play().toDart;

    // Expand the video to full height once playback starts
    video.style.height = 'auto';
    video.style.maxHeight = '340px';

    // Poll for real decoded frames — up to 15 s
    final deadline = DateTime.now().add(const Duration(seconds: 15));
    while (DateTime.now().isBefore(deadline)) {
      final rs = video.readyState;
      final vw = video.videoWidth;
      final vh = video.videoHeight;
      status.innerHTML =
          'Stream: $label &mdash; readyState=$rs ${vw}x${vh}&hellip;'.toJS;
      if (rs >= 2 && vw > 0 && vh > 0) break;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    final vw = video.videoWidth;
    final vh = video.videoHeight;
    if (vw == 0 || vh == 0) {
      status.innerHTML =
          '&#9888; Camera stream returned ${vw}x${vh} &mdash; '
          'no frames. Try Gallery.'.toJS;
      return;
    }

    // Extra settle: let Chrome decode 3 more frames
    await Future<void>.delayed(const Duration(milliseconds: 300));

    // ── SELF-TEST: draw one frame to verify pixels are non-black ────────
    final testCanvas = web.HTMLCanvasElement()..width = vw..height = vh;
    final tCtx = testCanvas.getContext('2d')! as web.CanvasRenderingContext2D;
    tCtx.drawImage(video as web.CanvasImageSource, 0, 0,
        vw.toDouble(), vh.toDouble());
    final testUrl = testCanvas.toDataURL('image/jpeg', 0.5.toJS);
    final pixelOk = testUrl.length > 1000; // black JPEG < ~200 bytes at q=0.5

    status.innerHTML =
        'Stream: $label &mdash; ${vw}x${vh} '
        '${pixelOk ? "&#9989; pixels OK" : "&#9888; frame looks black"}'.toJS;
    capBtn.disabled = false;
  } catch (e) {
    final msg = e.toString();
    if (msg.contains('NotAllowedError') ||
        msg.toLowerCase().contains('permission')) {
      status.innerHTML =
          '&#128683; Camera permission denied. '
          'Allow in the Chrome address bar, then tap Retry. '
          'Or use Gallery.'.toJS;
    } else if (msg.contains('NotFoundError')) {
      status.innerHTML =
          '&#128683; No camera found. Use Gallery.'.toJS;
    } else {
      status.innerHTML =
          '&#128683; $msg &mdash; use Gallery.'.toJS;
    }
  }
}

// ── Preview captured frame (Retake / Use Photo) ────────────────────────────

void _showPreview(
  web.HTMLDivElement card,
  web.HTMLDivElement status,
  web.HTMLDivElement btnRow,
  Uint8List bytes,
  void Function(Uint8List?) finish,
  web.HTMLButtonElement capBtn,
  web.HTMLParagraphElement hint,
  web.HTMLVideoElement video,
) {
  // Hide live video
  video.style.display = 'none';

  // Show snapshot
  final img = web.HTMLImageElement()..id = '_gst_snap';
  img.src = 'data:image/jpeg;base64,${_b64Encode(bytes)}';
  img.style
    ..width = '100%'
    ..borderRadius = '8px'
    ..maxHeight = '340px'
    ..objectFit = 'cover'
    ..display = 'block';
  final videoNode = card.querySelector('video');
  if (videoNode != null) {
    card.insertBefore(img, videoNode.nextSibling);
  } else {
    card.append(img);
  }

  status.innerHTML = 'Captured! Use this photo or retake.'.toJS;

  // Swap buttons
  btnRow.innerHTML = ''.toJS;
  final retake = _btn('&#8635; Retake', '#333', '#fff', '1px solid #ccc');
  retake.style.flex = '1';
  final use = _btn('&#10003; Use Photo', '#fff', '#1a56a0', 'none');
  use.style.flex = '1';

  retake.onclick = ((web.MouseEvent _) {
    web.document.getElementById('_gst_snap')?.remove();
    video.style.display = 'block';
    status.innerHTML = ''.toJS;
    btnRow.innerHTML = ''.toJS;
    capBtn.disabled = false;
    capBtn.innerHTML = '&#128247; Capture Photo'.toJS;
    btnRow.append(capBtn);
    final galBtn2 = _btn('&#128444; Gallery', '#333', '#fff', '1px solid #ccc');
    galBtn2.style.padding = '11px 14px';
    galBtn2.onclick = ((web.MouseEvent _) async {
      finish(null);
      final f = await ImagePicker().pickImage(
          source: ImageSource.gallery, imageQuality: 90);
      if (f != null && finish.toString().isNotEmpty) {
        finish(await f.readAsBytes());
      }
    }).toJS;
    btnRow.append(galBtn2);
  }).toJS;

  use.onclick = ((web.MouseEvent _) => finish(bytes)).toJS;
  btnRow.append(retake);
  btnRow.append(use);
}

// ── Helpers ────────────────────────────────────────────────────────────────

web.HTMLButtonElement _btn(String html, String color, String bg, String border) {
  final b = web.HTMLButtonElement();
  b.innerHTML = html.toJS;
  b.style
    ..padding = '11px 16px'
    ..borderRadius = '8px'
    ..border = border
    ..background = bg
    ..color = color
    ..fontSize = '13px'
    ..fontWeight = '600'
    ..cursor = 'pointer'
    ..fontFamily = 'inherit';
  return b;
}

String _b64Encode(Uint8List bytes) {
  const c = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  final b = StringBuffer();
  for (var i = 0; i < bytes.length; i += 3) {
    final b0 = bytes[i];
    final b1 = i + 1 < bytes.length ? bytes[i + 1] : 0;
    final b2 = i + 2 < bytes.length ? bytes[i + 2] : 0;
    b.write(c[(b0 >> 2) & 0x3F]);
    b.write(c[((b0 & 3) << 4) | (b1 >> 4)]);
    b.write(i + 1 < bytes.length ? c[((b1 & 0xF) << 2) | (b2 >> 6)] : '=');
    b.write(i + 2 < bytes.length ? c[b2 & 0x3F] : '=');
  }
  return b.toString();
}

Uint8List _b64Decode(String b64) {
  final s = b64.padRight((b64.length + 3) ~/ 4 * 4, '=');
  const c = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  final o = <int>[];
  for (var i = 0; i < s.length; i += 4) {
    final a = c.indexOf(s[i]); final b = c.indexOf(s[i+1]);
    final v = c.indexOf(s[i+2]); final d = c.indexOf(s[i+3]);
    final t = (a << 18) | (b << 12) | (v << 6) | d;
    o.add((t >> 16) & 0xFF);
    if (s[i+2] != '=') o.add((t >> 8) & 0xFF);
    if (s[i+3] != '=') o.add(t & 0xFF);
  }
  return Uint8List.fromList(o);
}