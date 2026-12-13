import 'clip_model.dart';

enum TrackKind {
  overlay,
  mainVideo,
  audio;

  static TrackKind fromName(String? value) {
    return TrackKind.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TrackKind.mainVideo,
    );
  }
}

/// Represents a single timeline lane (`V2`, `V1`, `A1`).
class TrackModel {
  const TrackModel({
    required this.id,
    required this.label,
    required this.kind,
    this.isMuted = false,
    this.isLocked = false,
    this.clips = const [],
  });

  final String id;
  final String label;
  final TrackKind kind;
  final bool isMuted;
  final bool isLocked;
  final List<ClipModel> clips;

  ClipModel? get firstClipOrNull => clips.isEmpty ? null : clips.first;

  TrackModel copyWith({
    String? id,
    String? label,
    TrackKind? kind,
    bool? isMuted,
    bool? isLocked,
    List<ClipModel>? clips,
  }) {
    return TrackModel(
      id: id ?? this.id,
      label: label ?? this.label,
      kind: kind ?? this.kind,
      isMuted: isMuted ?? this.isMuted,
      isLocked: isLocked ?? this.isLocked,
      clips: clips ?? this.clips,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'kind': kind.name,
        'isMuted': isMuted,
        'isLocked': isLocked,
        'clips': clips.map((c) => c.toJson()).toList(),
      };

  factory TrackModel.fromJson(Map<String, dynamic> json) {
    return TrackModel(
      id: json['id'] as String,
      label: json['label'] as String,
      kind: TrackKind.fromName(json['kind'] as String?),
      isMuted: json['isMuted'] as bool? ?? false,
      isLocked: json['isLocked'] as bool? ?? false,
      clips: (json['clips'] as List<dynamic>?)
              ?.map((e) => ClipModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}
