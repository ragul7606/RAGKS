import 'dart:convert';

import 'clip_model.dart';
import 'track_model.dart';

enum ResolutionPreset {
  res4k60('4K 60fps', 3840, 2160, 60),
  res1080p24('1080p 24fps', 1920, 1080, 24),
  res4k24('4K 24fps', 3840, 2160, 24),
  res1080p60('1080p 60fps', 1920, 1080, 60);

  const ResolutionPreset(this.badgeLabel, this.width, this.height, this.fps);
  final String badgeLabel;
  final int width;
  final int height;
  final int fps;

  static ResolutionPreset fromName(String? value) {
    return ResolutionPreset.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ResolutionPreset.res4k60,
    );
  }
}

enum AspectRatioMode {
  landscape16x9('16:9', 16 / 9),
  portrait9x16('9:16', 9 / 16);

  const AspectRatioMode(this.label, this.ratio);
  final String label;
  final double ratio;

  static AspectRatioMode fromName(String? value) {
    return AspectRatioMode.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AspectRatioMode.landscape16x9,
    );
  }
}

/// Top-level serializable video editing project used for Undo/Redo snapshots & export.
class ProjectModel {
  const ProjectModel({
    required this.id,
    required this.title,
    this.resolutionPreset = ResolutionPreset.res4k60,
    this.aspectRatio = AspectRatioMode.landscape16x9,
    this.tracks = const [],
  });

  final String id;
  final String title;
  final ResolutionPreset resolutionPreset;
  final AspectRatioMode aspectRatio;
  final List<TrackModel> tracks;

  double get totalDurationSeconds {
    var maxEnd = 0.0;
    for (final track in tracks) {
      for (final clip in track.clips) {
        if (clip.endTimeSeconds > maxEnd) {
          maxEnd = clip.endTimeSeconds;
        }
      }
    }
    return maxEnd <= 0.0 ? 10.0 : maxEnd;
  }

  TrackModel? getTrack(TrackKind kind) {
    for (final track in tracks) {
      if (track.kind == kind) return track;
    }
    return null;
  }

  ClipModel? findClipById(String? clipId) {
    if (clipId == null) return null;
    for (final track in tracks) {
      for (final clip in track.clips) {
        if (clip.id == clipId) return clip;
      }
    }
    return null;
  }

  ClipModel? activeMainVideoClipAt(double timeSeconds) {
    final v1 = getTrack(TrackKind.mainVideo);
    if (v1 == null) return null;
    for (final clip in v1.clips) {
      if (clip.containsTime(timeSeconds)) return clip;
    }
    return null;
  }

  List<ClipModel> activeOverlayClipsAt(double timeSeconds) {
    final v2 = getTrack(TrackKind.overlay);
    if (v2 == null || v2.isMuted) return const [];
    return v2.clips.where((c) => c.containsTime(timeSeconds)).toList();
  }

  ProjectModel copyWith({
    String? id,
    String? title,
    ResolutionPreset? resolutionPreset,
    AspectRatioMode? aspectRatio,
    List<TrackModel>? tracks,
  }) {
    return ProjectModel(
      id: id ?? this.id,
      title: title ?? this.title,
      resolutionPreset: resolutionPreset ?? this.resolutionPreset,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      tracks: tracks ?? this.tracks,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'resolutionPreset': resolutionPreset.name,
        'aspectRatio': aspectRatio.name,
        'tracks': tracks.map((t) => t.toJson()).toList(),
      };

  String toJsonString() => jsonEncode(toJson());

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    return ProjectModel(
      id: json['id'] as String,
      title: json['title'] as String,
      resolutionPreset:
          ResolutionPreset.fromName(json['resolutionPreset'] as String?),
      aspectRatio: AspectRatioMode.fromName(json['aspectRatio'] as String?),
      tracks: (json['tracks'] as List<dynamic>?)
              ?.map((e) => TrackModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }

  factory ProjectModel.fromJsonString(String raw) =>
      ProjectModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
