import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/engine/hald_lut_generator.dart';
import '../../core/theme/studio_theme.dart';
import '../../data/models/color_grade_model.dart';

/// Real-time Luma Waveform + RGB Parade scope overlay for Color Mode.
/// Computes post-grade values matching the GLSL shader pipeline so sliders
/// and color wheels visibly move the IRE waveform trace in real time.
class WaveformScopeOverlay extends StatelessWidget {
  const WaveformScopeOverlay({
    super.key,
    required this.rgbaPixels,
    required this.imageWidth,
    required this.imageHeight,
    required this.grade,
  });

  final Uint8List? rgbaPixels;
  final int imageWidth;
  final int imageHeight;
  final ColorGradeModel grade;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 178,
      height: 94,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: StudioTheme.scaffoldBg.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: StudioTheme.panelBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.graphic_eq_rounded,
                size: 11,
                color: StudioTheme.tealWaveform,
              ),
              const SizedBox(width: 4),
              Text(
                'LUMA / RGB SCOPE',
                style: StudioTheme.tabularMono.copyWith(
                  fontSize: 9,
                  color: StudioTheme.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                'IRE 100',
                style: StudioTheme.tabularMono.copyWith(
                  fontSize: 8,
                  color: StudioTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: _WaveformScopePainter(
                rgbaPixels: rgbaPixels,
                imageWidth: imageWidth,
                imageHeight: imageHeight,
                grade: grade,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WaveformScopePainter extends CustomPainter {
  _WaveformScopePainter({
    required this.rgbaPixels,
    required this.imageWidth,
    required this.imageHeight,
    required this.grade,
  });

  final Uint8List? rgbaPixels;
  final int imageWidth;
  final int imageHeight;
  final ColorGradeModel grade;

  @override
  void paint(Canvas canvas, Size size) {
    // IRE graticule lines (0, 25, 50, 75, 100)
    final gridPaint = Paint()
      ..color = StudioTheme.panelBorder.withValues(alpha: 0.7)
      ..strokeWidth = 0.7;
    for (var i = 0; i <= 4; i++) {
      final y = size.height * (i / 4.0);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final pixels = rgbaPixels;
    if (pixels == null || imageWidth <= 0 || imageHeight <= 0) {
      return;
    }

    final expGain = math.pow(2.0, grade.exposure).toDouble();
    final shOff = grade.shadows.toRgbOffset();
    final mdOff = grade.midtones.toRgbOffset();
    final hiOff = grade.highlights.toRgbOffset();

    final lumaPaint = Paint()
      ..color = StudioTheme.tealWaveform.withValues(alpha: 0.35)
      ..strokeWidth = 1.4;
    final rPaint = Paint()
      ..color = const Color(0xFFFF5252).withValues(alpha: 0.45)
      ..strokeWidth = 1.2;
    final gPaint = Paint()
      ..color = const Color(0xFF69F0AE).withValues(alpha: 0.40)
      ..strokeWidth = 1.2;
    final bPaint = Paint()
      ..color = const Color(0xFF40C4FF).withValues(alpha: 0.45)
      ..strokeWidth = 1.2;

    const cols = 48;
    const rows = 14;

    for (var cx = 0; cx < cols; cx++) {
      final px = ((cx / (cols - 1)) * (imageWidth - 1)).round();
      final drawX = (cx / (cols - 1)) * size.width;

      for (var ry = 0; ry < rows; ry++) {
        final py = ((ry / (rows - 1)) * (imageHeight - 1)).round();
        final idx = (py * imageWidth + px) * 4;
        if (idx + 2 >= pixels.length) continue;

        var r = (pixels[idx] / 255.0) * expGain;
        var g = (pixels[idx + 1] / 255.0) * expGain;
        var b = (pixels[idx + 2] / 255.0) * expGain;

        final luma = (0.2126 * r + 0.7152 * g + 0.0722 * b).clamp(0.0, 1.0);
        final shW = 1.0 - _smoothstep(0.0, 0.45, luma);
        final hiW = _smoothstep(0.55, 1.0, luma);
        final mdW = (1.0 - shW - hiW).clamp(0.0, 1.0);

        r = ((r + shOff[0] * shW + mdOff[0] * mdW + hiOff[0] * hiW) - 0.5) *
                grade.contrast +
            0.5;
        g = ((g + shOff[1] * shW + mdOff[1] * mdW + hiOff[1] * hiW) - 0.5) *
                grade.contrast +
            0.5;
        b = ((b + shOff[2] * shW + mdOff[2] * mdW + hiOff[2] * hiW) - 0.5) *
                grade.contrast +
            0.5;

        r = r.clamp(0.0, 1.0);
        g = g.clamp(0.0, 1.0);
        b = b.clamp(0.0, 1.0);

        final gray = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        r = (gray + (r - gray) * grade.saturation).clamp(0.0, 1.0);
        g = (gray + (g - gray) * grade.saturation).clamp(0.0, 1.0);
        b = (gray + (b - gray) * grade.saturation).clamp(0.0, 1.0);

        if (grade.lutPreset != LutPreset.none && grade.lutIntensity > 0.01) {
          final lut = HaldLutGenerator.transformRgb(grade.lutPreset, r, g, b);
          r = r + (lut[0] - r) * grade.lutIntensity;
          g = g + (lut[1] - g) * grade.lutIntensity;
          b = b + (lut[2] - b) * grade.lutIntensity;
        }

        final postLuma = (0.2126 * r + 0.7152 * g + 0.0722 * b).clamp(0.0, 1.0);

        canvas.drawCircle(
          Offset(drawX, (1.0 - postLuma) * size.height),
          0.9,
          lumaPaint,
        );
        canvas.drawCircle(
          Offset(drawX, (1.0 - r) * size.height),
          0.7,
          rPaint,
        );
        canvas.drawCircle(
          Offset(drawX, (1.0 - g) * size.height),
          0.7,
          gPaint,
        );
        canvas.drawCircle(
          Offset(drawX, (1.0 - b) * size.height),
          0.7,
          bPaint,
        );
      }
    }
  }

  double _smoothstep(double e0, double e1, double x) {
    final t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  @override
  bool shouldRepaint(covariant _WaveformScopePainter oldDelegate) {
    return oldDelegate.rgbaPixels != rgbaPixels || oldDelegate.grade != grade;
  }
}
