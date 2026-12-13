/// Animatable properties supported in PRO / VFX mode.
enum KeyframeProperty {
  positionX('Pos X', 0.0),
  positionY('Pos Y', 0.0),
  scale('Scale', 1.0),
  opacity('Opacity', 1.0);

  const KeyframeProperty(this.label, this.defaultValue);
  final String label;
  final double defaultValue;

  static KeyframeProperty fromName(String? name) {
    return KeyframeProperty.values.firstWhere(
      (e) => e.name == name,
      orElse: () => KeyframeProperty.scale,
    );
  }
}

enum KeyframeEasing {
  linear,
  easeInOut;

  static KeyframeEasing fromName(String? name) {
    return KeyframeEasing.values.firstWhere(
      (e) => e.name == name,
      orElse: () => KeyframeEasing.easeInOut,
    );
  }
}

/// Immutable keyframe diamond marker stored on a clip's timeline.
class KeyframeModel {
  const KeyframeModel({
    required this.id,
    required this.property,
    required this.timeOffsetSeconds,
    required this.value,
    this.easing = KeyframeEasing.easeInOut,
  });

  final String id;
  final KeyframeProperty property;
  final double timeOffsetSeconds;
  final double value;
  final KeyframeEasing easing;

  KeyframeModel copyWith({
    String? id,
    KeyframeProperty? property,
    double? timeOffsetSeconds,
    double? value,
    KeyframeEasing? easing,
  }) {
    return KeyframeModel(
      id: id ?? this.id,
      property: property ?? this.property,
      timeOffsetSeconds: timeOffsetSeconds ?? this.timeOffsetSeconds,
      value: value ?? this.value,
      easing: easing ?? this.easing,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'property': property.name,
        'timeOffsetSeconds': timeOffsetSeconds,
        'value': value,
        'easing': easing.name,
      };

  factory KeyframeModel.fromJson(Map<String, dynamic> json) {
    return KeyframeModel(
      id: json['id'] as String,
      property: KeyframeProperty.fromName(json['property'] as String?),
      timeOffsetSeconds: (json['timeOffsetSeconds'] as num).toDouble(),
      value: (json['value'] as num).toDouble(),
      easing: KeyframeEasing.fromName(json['easing'] as String?),
    );
  }

  /// Evaluates the interpolated value for [property] at [localTimeSeconds].
  static double evaluate(
    List<KeyframeModel> keyframes,
    KeyframeProperty property,
    double localTimeSeconds,
  ) {
    final matching = keyframes
        .where((k) => k.property == property)
        .toList()
      ..sort((a, b) => a.timeOffsetSeconds.compareTo(b.timeOffsetSeconds));

    if (matching.isEmpty) return property.defaultValue;
    if (localTimeSeconds <= matching.first.timeOffsetSeconds) {
      return matching.first.value;
    }
    if (localTimeSeconds >= matching.last.timeOffsetSeconds) {
      return matching.last.value;
    }

    for (var i = 0; i < matching.length - 1; i++) {
      final a = matching[i];
      final b = matching[i + 1];
      if (localTimeSeconds >= a.timeOffsetSeconds &&
          localTimeSeconds <= b.timeOffsetSeconds) {
        final span = b.timeOffsetSeconds - a.timeOffsetSeconds;
        if (span <= 0.0001) return b.value;
        var t = ((localTimeSeconds - a.timeOffsetSeconds) / span).clamp(0.0, 1.0);
        if (a.easing == KeyframeEasing.easeInOut) {
          // Smoothstep Hermite interpolation
          t = t * t * (3.0 - 2.0 * t);
        }
        return a.value + (b.value - a.value) * t;
      }
    }
    return property.defaultValue;
  }
}
