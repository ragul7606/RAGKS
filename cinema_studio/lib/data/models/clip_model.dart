import 'color_grade_model.dart';
import 'keyframe_model.dart';

enum ClipType {
  video,
  overlay,
  text,
  audio;

  static ClipType fromName(String? value) {
    return ClipType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ClipType.video,
    );
  }
}

enum BlendModeType {
  normal('Normal'),
  screen('Screen'),
  multiply('Multiply'),
  overlay('Overlay'),
  add('Add / Linear Dodge');

  const BlendModeType(this.label);
  final String label;

  static BlendModeType fromName(String? value) {
    return BlendModeType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => BlendModeType.normal,
    );
  }
}

enum TransitionType {
  none('None'),
  crossDissolve('Cross Dissolve'),
  whipPan('Whip Pan'),
  filmBurn('Film Burn');

  const TransitionType(this.label);
  final String label;

  static TransitionType fromName(String? value) {
    return TransitionType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TransitionType.none,
    );
  }
}

enum SampleSceneStyle {
  neonStreet,
  goldenPortrait,
  alpineDrone,
  cyberTitle,
  synthPulse;

  static SampleSceneStyle fromName(String? value) {
    return SampleSceneStyle.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SampleSceneStyle.neonStreet,
    );
  }
}

/// Immutable timeline clip supporting trimming, speed ramping, VFX, audio EQ, and grading.
class ClipModel {
  const ClipModel({
    required this.id,
    required this.name,
    required this.type,
    required this.startTimeSeconds,
    required this.durationSeconds,
    this.mediaPath = '',
    this.isSample = true,
    this.sampleStyle = SampleSceneStyle.neonStreet,
    this.sourceStartSeconds = 0.0,
    this.sourceDurationSeconds = 12.0,
    this.speed = 1.0,
    this.speedCurvePoints = const [1.0, 1.0, 1.0, 1.0],
    this.volume = 1.0,
    this.hasAiCutout = false,
    this.hasAutoCaptions = false,
    this.captionText = '',
    this.overlayText = '',
    this.transitionIn = TransitionType.none,
    this.blendMode = BlendModeType.normal,
    this.maskEnabled = false,
    this.maskFeather = 0.25,
    this.motionTracked = false,
    this.audioEqPreset = 'Studio Flat',
    this.voiceDenoiseAmount = 0.0,
    this.colorGrade = ColorGradeModel.neutral,
    this.keyframes = const [],
    this.waveformPeaks = const [],
  });

  final String id;
  final String name;
  final ClipType type;
  final double startTimeSeconds;
  final double durationSeconds;
  final String mediaPath;
  final bool isSample;
  final SampleSceneStyle sampleStyle;
  final double sourceStartSeconds;
  final double sourceDurationSeconds;
  final double speed; // 0.25 .. 4.0
  final List<double> speedCurvePoints;
  final double volume; // 0.0 .. 1.5
  final bool hasAiCutout;
  final bool hasAutoCaptions;
  final String captionText;
  final String overlayText;
  final TransitionType transitionIn;
  final BlendModeType blendMode;
  final bool maskEnabled;
  final double maskFeather;
  final bool motionTracked;
  final String audioEqPreset;
  final double voiceDenoiseAmount;
  final ColorGradeModel colorGrade;
  final List<KeyframeModel> keyframes;
  final List<double> waveformPeaks;

  double get endTimeSeconds => startTimeSeconds + durationSeconds;

  double get maxTrimmedDuration =>
      ((sourceDurationSeconds - sourceStartSeconds) / speed)
          .clamp(0.4, 3600.0);

  bool containsTime(double timeSeconds) =>
      timeSeconds >= startTimeSeconds && timeSeconds < endTimeSeconds;

  ClipModel copyWith({
    String? id,
    String? name,
    ClipType? type,
    double? startTimeSeconds,
    double? durationSeconds,
    String? mediaPath,
    bool? isSample,
    SampleSceneStyle? sampleStyle,
    double? sourceStartSeconds,
    double? sourceDurationSeconds,
    double? speed,
    List<double>? speedCurvePoints,
    double? volume,
    bool? hasAiCutout,
    bool? hasAutoCaptions,
    String? captionText,
    String? overlayText,
    TransitionType? transitionIn,
    BlendModeType? blendMode,
    bool? maskEnabled,
    double? maskFeather,
    bool? motionTracked,
    String? audioEqPreset,
    double? voiceDenoiseAmount,
    ColorGradeModel? colorGrade,
    List<KeyframeModel>? keyframes,
    List<double>? waveformPeaks,
  }) {
    return ClipModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      startTimeSeconds: startTimeSeconds ?? this.startTimeSeconds,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      mediaPath: mediaPath ?? this.mediaPath,
      isSample: isSample ?? this.isSample,
      sampleStyle: sampleStyle ?? this.sampleStyle,
      sourceStartSeconds: sourceStartSeconds ?? this.sourceStartSeconds,
      sourceDurationSeconds:
          sourceDurationSeconds ?? this.sourceDurationSeconds,
      speed: speed ?? this.speed,
      speedCurvePoints: speedCurvePoints ?? this.speedCurvePoints,
      volume: volume ?? this.volume,
      hasAiCutout: hasAiCutout ?? this.hasAiCutout,
      hasAutoCaptions: hasAutoCaptions ?? this.hasAutoCaptions,
      captionText: captionText ?? this.captionText,
      overlayText: overlayText ?? this.overlayText,
      transitionIn: transitionIn ?? this.transitionIn,
      blendMode: blendMode ?? this.blendMode,
      maskEnabled: maskEnabled ?? this.maskEnabled,
      maskFeather: maskFeather ?? this.maskFeather,
      motionTracked: motionTracked ?? this.motionTracked,
      audioEqPreset: audioEqPreset ?? this.audioEqPreset,
      voiceDenoiseAmount: voiceDenoiseAmount ?? this.voiceDenoiseAmount,
      colorGrade: colorGrade ?? this.colorGrade,
      keyframes: keyframes ?? this.keyframes,
      waveformPeaks: waveformPeaks ?? this.waveformPeaks,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'startTimeSeconds': startTimeSeconds,
        'durationSeconds': durationSeconds,
        'mediaPath': mediaPath,
        'isSample': isSample,
        'sampleStyle': sampleStyle.name,
        'sourceStartSeconds': sourceStartSeconds,
        'sourceDurationSeconds': sourceDurationSeconds,
        'speed': speed,
        'speedCurvePoints': speedCurvePoints,
        'volume': volume,
        'hasAiCutout': hasAiCutout,
        'hasAutoCaptions': hasAutoCaptions,
        'captionText': captionText,
        'overlayText': overlayText,
        'transitionIn': transitionIn.name,
        'blendMode': blendMode.name,
        'maskEnabled': maskEnabled,
        'maskFeather': maskFeather,
        'motionTracked': motionTracked,
        'audioEqPreset': audioEqPreset,
        'voiceDenoiseAmount': voiceDenoiseAmount,
        'colorGrade': colorGrade.toJson(),
        'keyframes': keyframes.map((k) => k.toJson()).toList(),
        'waveformPeaks': waveformPeaks,
      };

  factory ClipModel.fromJson(Map<String, dynamic> json) {
    return ClipModel(
      id: json['id'] as String,
      name: json['name'] as String,
      type: ClipType.fromName(json['type'] as String?),
      startTimeSeconds: (json['startTimeSeconds'] as num).toDouble(),
      durationSeconds: (json['durationSeconds'] as num).toDouble(),
      mediaPath: json['mediaPath'] as String? ?? '',
      isSample: json['isSample'] as bool? ?? true,
      sampleStyle: SampleSceneStyle.fromName(json['sampleStyle'] as String?),
      sourceStartSeconds:
          (json['sourceStartSeconds'] as num?)?.toDouble() ?? 0.0,
      sourceDurationSeconds:
          (json['sourceDurationSeconds'] as num?)?.toDouble() ?? 12.0,
      speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
      speedCurvePoints: (json['speedCurvePoints'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          const [1.0, 1.0, 1.0, 1.0],
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      hasAiCutout: json['hasAiCutout'] as bool? ?? false,
      hasAutoCaptions: json['hasAutoCaptions'] as bool? ?? false,
      captionText: json['captionText'] as String? ?? '',
      overlayText: json['overlayText'] as String? ?? '',
      transitionIn: TransitionType.fromName(json['transitionIn'] as String?),
      blendMode: BlendModeType.fromName(json['blendMode'] as String?),
      maskEnabled: json['maskEnabled'] as bool? ?? false,
      maskFeather: (json['maskFeather'] as num?)?.toDouble() ?? 0.25,
      motionTracked: json['motionTracked'] as bool? ?? false,
      audioEqPreset: json['audioEqPreset'] as String? ?? 'Studio Flat',
      voiceDenoiseAmount:
          (json['voiceDenoiseAmount'] as num?)?.toDouble() ?? 0.0,
      colorGrade: ColorGradeModel.fromJson(
          json['colorGrade'] as Map<String, dynamic>?),
      keyframes: (json['keyframes'] as List<dynamic>?)
              ?.map((e) => KeyframeModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      waveformPeaks: (json['waveformPeaks'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          const [],
    );
  }
}
