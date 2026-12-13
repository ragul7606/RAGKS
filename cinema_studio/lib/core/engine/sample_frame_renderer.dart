import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../data/models/clip_model.dart';

/// Generates dynamic cinema sample frames (`ui.Image`) for pre-loaded clips
/// so the live GLSL FragmentShader and Waveform Scope run out-of-the-box at 60fps.
class SampleFrameRenderer {
  SampleFrameRenderer._();

  static const int frameWidth = 320;
  static const int frameHeight = 180;

  static final Map<String, ui.Image> _frameCache = {};

  /// Renders a cinematic procedural frame for [style] at quantized time [localTime].
  /// Uses 15fps bucketed caching during scrubbing/playback to keep memory & CPU tiny
  /// while the GPU FragmentShader runs at full 60fps on every slider/wheel drag.
  static Future<ui.Image> getSampleFrame(
    SampleSceneStyle style,
    double localTime,
  ) async {
    final bucket = (localTime * 12).round();
    final key = '${style.name}_$bucket';
    final cached = _frameCache[key];
    if (cached != null) return cached;

    if (_frameCache.length > 48) {
      final oldestKey = _frameCache.keys.first;
      _frameCache.remove(oldestKey);
    }

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(0, 0, frameWidth.toDouble(), frameHeight.toDouble()),
    );
    _paintScene(canvas, style, bucket / 12.0);
    final picture = recorder.endRecording();
    final image = await picture.toImage(frameWidth, frameHeight);
    _frameCache[key] = image;
    return image;
  }

  /// Extracts a quick RGB pixel sample buffer from [image] for the Waveform Scope.
  static Future<Uint8List?> extractRgbaBytes(ui.Image image) async {
    final byteData =
        await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return byteData?.buffer.asUint8List();
  }

  static void _paintScene(
    ui.Canvas canvas,
    SampleSceneStyle style,
    double t,
  ) {
    final w = frameWidth.toDouble();
    final h = frameHeight.toDouble();
    final rect = ui.Rect.fromLTWH(0, 0, w, h);

    switch (style) {
      case SampleSceneStyle.neonStreet:
        _paintNeonStreet(canvas, rect, w, h, t);
        break;
      case SampleSceneStyle.goldenPortrait:
        _paintGoldenPortrait(canvas, rect, w, h, t);
        break;
      case SampleSceneStyle.alpineDrone:
        _paintAlpineDrone(canvas, rect, w, h, t);
        break;
      case SampleSceneStyle.cyberTitle:
      case SampleSceneStyle.synthPulse:
        _paintNeonStreet(canvas, rect, w, h, t);
        break;
    }
  }

  static void _paintNeonStreet(
    ui.Canvas canvas,
    ui.Rect rect,
    double w,
    double h,
    double t,
  ) {
    // Deep twilight sky gradient
    final skyPaint = ui.Paint()
      ..shader = ui.Gradient.linear(
        const ui.Offset(0, 0),
        ui.Offset(0, h),
        const [
          ui.Color(0xFF0A1424),
          ui.Color(0xFF172B46),
          ui.Color(0xFF1D1022),
          ui.Color(0xFF090B10),
        ],
        const [0.0, 0.45, 0.65, 1.0],
      );
    canvas.drawRect(rect, skyPaint);

    // Distant skyline silhouettes with neon signs
    final buildings = [0.08, 0.22, 0.36, 0.56, 0.72, 0.88];
    for (var i = 0; i < buildings.length; i++) {
      final bx = buildings[i] * w;
      final bw = 28.0 + (i % 3) * 14.0;
      final bh = 54.0 + (i % 4) * 18.0;
      final bRect = ui.Rect.fromLTWH(bx - bw / 2, h * 0.62 - bh, bw, bh);
      canvas.drawRect(bRect, ui.Paint()..color = const ui.Color(0xFF0D111A));

      // Neon signage
      final signColor = i.isEven
          ? const ui.Color(0xFFFF5A36)
          : const ui.Color(0xFF00E5FF);
      canvas.drawRect(
        ui.Rect.fromLTWH(bx - 6, h * 0.62 - bh + 12, 12, 5),
        ui.Paint()
          ..color = signColor
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4),
      );
    }

    // Moving headlights / bokeh orbs
    final shift = (t * 28.0) % w;
    for (var i = 0; i < 6; i++) {
      final cx = (i * 58.0 + shift) % (w + 40) - 20;
      final cy = h * 0.66 + (i % 2) * 10.0;
      final color = i % 2 == 0
          ? const ui.Color(0xCCFF8A3D)
          : const ui.Color(0xCC26E0D6);
      canvas.drawCircle(
        ui.Offset(cx, cy),
        10.0 + (i % 3) * 4.0,
        ui.Paint()
          ..color = color
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 7),
      );
    }

    // Wet asphalt reflections
    final roadPaint = ui.Paint()
      ..shader = ui.Gradient.linear(
        ui.Offset(0, h * 0.62),
        ui.Offset(0, h),
        const [
          ui.Color(0xAA0C1320),
          ui.Color(0xFF07080D),
        ],
      );
    canvas.drawRect(ui.Rect.fromLTWH(0, h * 0.62, w, h * 0.38), roadPaint);

    // Light streaks on wet street
    for (var i = 0; i < 5; i++) {
      final sx = ((i * 64.0 + shift * 0.6) % w);
      canvas.drawRect(
        ui.Rect.fromLTWH(sx, h * 0.66, 8, h * 0.3),
        ui.Paint()
          ..color = i.isEven
              ? const ui.Color(0x44FF6E40)
              : const ui.Color(0x4400E5FF)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 6),
      );
    }
  }

  static void _paintGoldenPortrait(
    ui.Canvas canvas,
    ui.Rect rect,
    double w,
    double h,
    double t,
  ) {
    final bg = ui.Paint()
      ..shader = ui.Gradient.radial(
        ui.Offset(w * 0.65, h * 0.32),
        w * 0.85,
        const [
          ui.Color(0xFFFFC57A),
          ui.Color(0xFFC86D3B),
          ui.Color(0xFF4B2527),
          ui.Color(0xFF1A1118),
        ],
        const [0.0, 0.32, 0.68, 1.0],
      );
    canvas.drawRect(rect, bg);

    // Golden sun flare drifting gently
    final flareX = w * (0.64 + 0.04 * math.sin(t * 1.4));
    final flareY = h * (0.30 + 0.03 * math.cos(t * 1.1));
    canvas.drawCircle(
      ui.Offset(flareX, flareY),
      34,
      ui.Paint()
        ..color = const ui.Color(0x66FFE2B0)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 18),
    );

    // Subject silhouette + rim light (warm skin/portrait tones for color wheels)
    final headCenter = ui.Offset(w * 0.44, h * 0.44);
    canvas.drawOval(
      ui.Rect.fromCenter(center: ui.Offset(w * 0.44, h * 0.86), width: 112, height: 110),
      ui.Paint()..color = const ui.Color(0xFF281A1D),
    );
    canvas.drawCircle(
      headCenter,
      26,
      ui.Paint()..color = const ui.Color(0xFFD69472),
    );
    // Rim highlight
    canvas.drawArc(
      ui.Rect.fromCircle(center: headCenter, radius: 26),
      -0.9,
      1.8,
      false,
      ui.Paint()
        ..color = const ui.Color(0xFFFFD8A6)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 2),
    );
  }

  static void _paintAlpineDrone(
    ui.Canvas canvas,
    ui.Rect rect,
    double w,
    double h,
    double t,
  ) {
    final sky = ui.Paint()
      ..shader = ui.Gradient.linear(
        const ui.Offset(0, 0),
        ui.Offset(0, h * 0.68),
        const [
          ui.Color(0xFF1B2B45),
          ui.Color(0xFF4F789B),
          ui.Color(0xFFE7B38B),
        ],
      );
    canvas.drawRect(rect, sky);

    final pan = (t * 8.0) % 40.0;

    // Far ridge
    final farPath = ui.Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.56)
      ..lineTo(w * 0.25 - pan * 0.3, h * 0.36)
      ..lineTo(w * 0.52 - pan * 0.3, h * 0.48)
      ..lineTo(w * 0.80 - pan * 0.3, h * 0.30)
      ..lineTo(w, h * 0.46)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(farPath, ui.Paint()..color = const ui.Color(0xFF33475C));

    // Mid snow-lit ridge
    final midPath = ui.Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.68)
      ..lineTo(w * 0.18 + pan * 0.2, h * 0.48)
      ..lineTo(w * 0.45 + pan * 0.2, h * 0.62)
      ..lineTo(w * 0.72 + pan * 0.2, h * 0.44)
      ..lineTo(w, h * 0.60)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(midPath, ui.Paint()..color = const ui.Color(0xFF1F2B38));

    // Foreground pine ridge
    final nearPath = ui.Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.78)
      ..lineTo(w * 0.35, h * 0.68)
      ..lineTo(w * 0.68, h * 0.76)
      ..lineTo(w, h * 0.66)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(nearPath, ui.Paint()..color = const ui.Color(0xFF0E131A));
  }
}
