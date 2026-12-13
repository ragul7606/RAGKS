import 'dart:math' as math;

/// Built-in 3D LUT presets supported by both the GLSL preview shader and FFmpeg export.
enum LutPreset {
  none('None', 'identity'),
  tealOrange('Teal & Orange', 'teal_orange.cube'),
  kodak2383('Kodak 2383', 'kodak_2383.cube'),
  moodyDark('Moody Dark', 'moody_dark.cube'),
  bleachBypass('Bleach Bypass', 'bleach_bypass.cube');

  const LutPreset(this.label, this.cubeFileName);
  final String label;
  final String cubeFileName;

  static LutPreset fromName(String? value) {
    return LutPreset.values.firstWhere(
      (e) => e.name == value,
      orElse: () => LutPreset.none,
    );
  }
}

/// Normalized 2D vector inside a circular 3-Way Color Wheel (radius <= 1.0).
class ColorWheelValue {
  const ColorWheelValue({this.dx = 0.0, this.dy = 0.0, this.lift = 0.0});

  static const ColorWheelValue zero = ColorWheelValue();

  /// Horizontal wheel offset (-1.0 to 1.0), angle maps to RGB hue.
  final double dx;

  /// Vertical wheel offset (-1.0 to 1.0), angle maps to RGB hue.
  final double dy;

  /// Luminance master trim (-0.3 to 0.3).
  final double lift;

  double get magnitude => math.min(1.0, math.sqrt(dx * dx + dy * dy));

  /// Converts the polar wheel coordinate into a subtle RGB tint offset for the shader.
  List<double> toRgbOffset({double strength = 0.28}) {
    if (dx == 0 && dy == 0 && lift == 0) {
      return [0.0, 0.0, 0.0];
    }
    // Map wheel angle to RGB chromaticity using cosine phase offsets.
    // Right (+x) -> Red/Warm, Up (-y in screen coords) -> Yellow/Green, Left -> Cyan/Blue.
    final angle = math.atan2(-dy, dx);
    final mag = magnitude * strength;
    final r = math.cos(angle) * mag + lift;
    final g = math.cos(angle - (2.0 * math.pi / 3.0)) * mag + lift;
    final b = math.cos(angle + (2.0 * math.pi / 3.0)) * mag + lift;
    return [r, g, b];
  }

  ColorWheelValue clamped() {
    final len = math.sqrt(dx * dx + dy * dy);
    if (len <= 1.0) return this;
    return ColorWheelValue(dx: dx / len, dy: dy / len, lift: lift);
  }

  ColorWheelValue copyWith({double? dx, double? dy, double? lift}) {
    return ColorWheelValue(
      dx: dx ?? this.dx,
      dy: dy ?? this.dy,
      lift: lift ?? this.lift,
    ).clamped();
  }

  Map<String, dynamic> toJson() => {
        'dx': dx,
        'dy': dy,
        'lift': lift,
      };

  factory ColorWheelValue.fromJson(Map<String, dynamic>? json) {
    if (json == null) return ColorWheelValue.zero;
    return ColorWheelValue(
      dx: (json['dx'] as num?)?.toDouble() ?? 0.0,
      dy: (json['dy'] as num?)?.toDouble() ?? 0.0,
      lift: (json['lift'] as num?)?.toDouble() ?? 0.0,
    ).clamped();
  }

  @override
  bool operator ==(Object other) =>
      other is ColorWheelValue &&
      other.dx == dx &&
      other.dy == dy &&
      other.lift == lift;

  @override
  int get hashCode => Object.hash(dx, dy, lift);
}

/// Complete color grading state for a clip.
class ColorGradeModel {
  const ColorGradeModel({
    this.lutPreset = LutPreset.none,
    this.lutIntensity = 0.75,
    this.exposure = 0.0,
    this.contrast = 1.0,
    this.saturation = 1.0,
    this.shadows = ColorWheelValue.zero,
    this.midtones = ColorWheelValue.zero,
    this.highlights = ColorWheelValue.zero,
    this.hueShift = 0.0,
    this.selectiveSaturation = 0.0,
    this.vignette = 0.0,
  });

  static const ColorGradeModel neutral = ColorGradeModel();

  final LutPreset lutPreset;
  final double lutIntensity; // 0.0 .. 1.0
  final double exposure; // -2.0 .. +2.0 stops
  final double contrast; // 0.5 .. 1.8
  final double saturation; // 0.0 .. 2.0
  final ColorWheelValue shadows;
  final ColorWheelValue midtones;
  final ColorWheelValue highlights;
  final double hueShift; // -0.5 .. 0.5
  final double selectiveSaturation; // -1.0 .. 1.0
  final double vignette; // 0.0 .. 1.0

  bool get isNeutral =>
      lutPreset == LutPreset.none &&
      exposure == 0.0 &&
      contrast == 1.0 &&
      saturation == 1.0 &&
      shadows == ColorWheelValue.zero &&
      midtones == ColorWheelValue.zero &&
      highlights == ColorWheelValue.zero &&
      hueShift == 0.0 &&
      selectiveSaturation == 0.0 &&
      vignette == 0.0;

  ColorGradeModel copyWith({
    LutPreset? lutPreset,
    double? lutIntensity,
    double? exposure,
    double? contrast,
    double? saturation,
    ColorWheelValue? shadows,
    ColorWheelValue? midtones,
    ColorWheelValue? highlights,
    double? hueShift,
    double? selectiveSaturation,
    double? vignette,
  }) {
    return ColorGradeModel(
      lutPreset: lutPreset ?? this.lutPreset,
      lutIntensity: (lutIntensity ?? this.lutIntensity).clamp(0.0, 1.0),
      exposure: (exposure ?? this.exposure).clamp(-2.0, 2.0),
      contrast: (contrast ?? this.contrast).clamp(0.5, 1.8),
      saturation: (saturation ?? this.saturation).clamp(0.0, 2.0),
      shadows: shadows ?? this.shadows,
      midtones: midtones ?? this.midtones,
      highlights: highlights ?? this.highlights,
      hueShift: (hueShift ?? this.hueShift).clamp(-0.5, 0.5),
      selectiveSaturation:
          (selectiveSaturation ?? this.selectiveSaturation).clamp(-1.0, 1.0),
      vignette: (vignette ?? this.vignette).clamp(0.0, 1.0),
    );
  }

  Map<String, dynamic> toJson() => {
        'lutPreset': lutPreset.name,
        'lutIntensity': lutIntensity,
        'exposure': exposure,
        'contrast': contrast,
        'saturation': saturation,
        'shadows': shadows.toJson(),
        'midtones': midtones.toJson(),
        'highlights': highlights.toJson(),
        'hueShift': hueShift,
        'selectiveSaturation': selectiveSaturation,
        'vignette': vignette,
      };

  factory ColorGradeModel.fromJson(Map<String, dynamic>? json) {
    if (json == null) return ColorGradeModel.neutral;
    return ColorGradeModel(
      lutPreset: LutPreset.fromName(json['lutPreset'] as String?),
      lutIntensity: (json['lutIntensity'] as num?)?.toDouble() ?? 0.75,
      exposure: (json['exposure'] as num?)?.toDouble() ?? 0.0,
      contrast: (json['contrast'] as num?)?.toDouble() ?? 1.0,
      saturation: (json['saturation'] as num?)?.toDouble() ?? 1.0,
      shadows: ColorWheelValue.fromJson(
          json['shadows'] as Map<String, dynamic>?),
      midtones: ColorWheelValue.fromJson(
          json['midtones'] as Map<String, dynamic>?),
      highlights: ColorWheelValue.fromJson(
          json['highlights'] as Map<String, dynamic>?),
      hueShift: (json['hueShift'] as num?)?.toDouble() ?? 0.0,
      selectiveSaturation:
          (json['selectiveSaturation'] as num?)?.toDouble() ?? 0.0,
      vignette: (json['vignette'] as num?)?.toDouble() ?? 0.0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorGradeModel &&
      other.lutPreset == lutPreset &&
      other.lutIntensity == lutIntensity &&
      other.exposure == exposure &&
      other.contrast == contrast &&
      other.saturation == saturation &&
      other.shadows == shadows &&
      other.midtones == midtones &&
      other.highlights == highlights &&
      other.hueShift == hueShift &&
      other.selectiveSaturation == selectiveSaturation &&
      other.vignette == vignette;

  @override
  int get hashCode => Object.hash(
        lutPreset,
        lutIntensity,
        exposure,
        contrast,
        saturation,
        shadows,
        midtones,
        highlights,
        hueShift,
        selectiveSaturation,
        vignette,
      );
}
