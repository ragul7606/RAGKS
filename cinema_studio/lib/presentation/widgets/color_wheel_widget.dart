import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/studio_theme.dart';
import '../../data/models/color_grade_model.dart';

/// Interactive circular DaVinci-style 3-Way Color Wheel (`SHADOWS`, `MIDTONES`, `HIGHLIGHTS`)
/// with sweep chromatic gradient, touch-draggable center puck, luminance trim slider,
/// and double-tap to reset.
class ColorWheelWidget extends StatelessWidget {
  const ColorWheelWidget({
    super.key,
    required this.title,
    required this.value,
    required this.onDragStart,
    required this.onChanged,
    required this.onDragEnd,
    required this.onReset,
    this.size = 96.0,
  });

  final String title;
  final ColorWheelValue value;
  final VoidCallback onDragStart;
  final ValueChanged<ColorWheelValue> onChanged;
  final VoidCallback onDragEnd;
  final VoidCallback onReset;
  final double size;

  void _updateFromLocalPosition(Offset localPos) {
    final radius = size / 2.0;
    final center = Offset(radius, radius);
    final delta = localPos - center;
    var nx = delta.dx / (radius - 8);
    var ny = delta.dy / (radius - 8);
    final dist = math.sqrt(nx * nx + ny * ny);
    if (dist > 1.0) {
      nx /= dist;
      ny /= dist;
    }
    onChanged(value.copyWith(dx: nx, dy: ny));
  }

  @override
  Widget build(BuildContext context) {
    final radius = size / 2.0;
    final puckTravel = radius - 10.0;
    final puckOffset = Offset(
      radius + value.dx * puckTravel,
      radius + value.dy * puckTravel,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: StudioTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 5),
        GestureDetector(
          onDoubleTap: onReset,
          onPanStart: (d) {
            onDragStart();
            _updateFromLocalPosition(d.localPosition);
          },
          onPanUpdate: (d) => _updateFromLocalPosition(d.localPosition),
          onPanEnd: (_) => onDragEnd(),
          child: SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: _ColorWheelPainter(
                puckOffset: puckOffset,
                isNeutral: value == ColorWheelValue.zero,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: size + 8,
          height: 18,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2.0,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4.5),
            ),
            child: Slider(
              value: value.lift.clamp(-0.3, 0.3),
              min: -0.3,
              max: 0.3,
              onChangeStart: (_) => onDragStart(),
              onChanged: (v) => onChanged(value.copyWith(lift: v)),
              onChangeEnd: (_) => onDragEnd(),
            ),
          ),
        ),
        Text(
          value.lift >= 0
              ? '+${value.lift.toStringAsFixed(2)}'
              : value.lift.toStringAsFixed(2),
          style: StudioTheme.tabularMono.copyWith(
            fontSize: 9.5,
            color: StudioTheme.textMuted,
          ),
        ),
      ],
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  _ColorWheelPainter({
    required this.puckOffset,
    required this.isNeutral,
  });

  final Offset puckOffset;
  final bool isNeutral;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 2;

    // Chromatic SweepGradient matching polar angle -> RGB hue mapping
    const sweepColors = [
      Color(0xFFFF3B30), // 0 rad: Red
      Color(0xFFAF52DE), // Magenta/Violet
      Color(0xFF007AFF), // Blue
      Color(0xFF00C7BE), // Cyan/Teal
      Color(0xFF34C759), // Green
      Color(0xFFFFCC00), // Yellow
      Color(0xFFFF3B30), // Wrap to Red
    ];

    final wheelPaint = Paint()
      ..shader = const SweepGradient(colors: sweepColors)
          .createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, wheelPaint);

    // Radial saturation falloff toward neutral dark center for studio contrast
    final radialFade = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF24242A),
          const Color(0xCC24242A),
          Colors.transparent,
        ],
        stops: const [0.0, 0.36, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, radialFade);

    // Outer precision ring & center crosshair
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = StudioTheme.panelBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    final crossPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(center.dx - 7, center.dy),
      Offset(center.dx + 7, center.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - 7),
      Offset(center.dx, center.dy + 7),
      crossPaint,
    );

    // Line from center to puck when offset
    if (!isNeutral) {
      canvas.drawLine(
        center,
        puckOffset,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..strokeWidth = 1.1,
      );
    }

    // Draggable Center Puck
    canvas.drawCircle(
      puckOffset,
      6.5,
      Paint()..color = Colors.black.withValues(alpha: 0.7),
    );
    canvas.drawCircle(
      puckOffset,
      5.5,
      Paint()
        ..color = isNeutral ? Colors.white : StudioTheme.amberGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _ColorWheelPainter oldDelegate) {
    return oldDelegate.puckOffset != puckOffset ||
        oldDelegate.isNeutral != isNeutral;
  }
}
