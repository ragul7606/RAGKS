import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/models/clip_model.dart';
import '../../data/models/color_grade_model.dart';
import '../../data/models/keyframe_model.dart';
import '../../data/models/project_model.dart';
import '../../data/models/sample_project_factory.dart';
import '../../data/models/track_model.dart';
import 'editor_command.dart';

enum EditorMode {
  cut('CUT'),
  color('COLOR'),
  proVfx('PRO / VFX');

  const EditorMode(this.label);
  final String label;
}

enum ColorDockTab {
  luts('LUTs'),
  basicLight('Basic Light'),
  colorWheels('Color Wheels'),
  hslVignette('HSL / Vignette');

  const ColorDockTab(this.label);
  final String label;
}

enum ProVfxTool {
  keyframe('Keyframe'),
  speedGraph('Speed Graph'),
  penMask('Pen Mask'),
  motionTrack('Motion Track'),
  blendMode('Blend Mode'),
  audioEq('Audio EQ'),
  voiceDenoise('Voice De-Noise');

  const ProVfxTool(this.label);
  final String label;
}

class EditorState {
  const EditorState({
    required this.project,
    this.mode = EditorMode.cut,
    this.colorTab = ColorDockTab.colorWheels,
    this.activeProTool = ProVfxTool.keyframe,
    this.playheadSeconds = 1.8,
    this.isPlaying = false,
    this.pixelsPerSecond = 64.0,
    this.selectedClipId = 'clip_v1_01',
    this.selectedKeyframeProperty = KeyframeProperty.scale,
    this.showWaveformScope = false,
    this.isFullscreen = false,
    this.undoStack = const [],
    this.redoStack = const [],
    this.statusToast,
  });

  final ProjectModel project;
  final EditorMode mode;
  final ColorDockTab colorTab;
  final ProVfxTool activeProTool;
  final double playheadSeconds;
  final bool isPlaying;
  final double pixelsPerSecond;
  final String? selectedClipId;
  final KeyframeProperty selectedKeyframeProperty;
  final bool showWaveformScope;
  final bool isFullscreen;
  final List<EditorSnapshotCommand> undoStack;
  final List<EditorSnapshotCommand> redoStack;
  final String? statusToast;

  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;

  ClipModel? get selectedClip => project.findClipById(selectedClipId);

  /// Returns the clip currently targeted for Color Grading or VFX operations:
  /// prefers the explicitly selected clip, otherwise falls back to the V1 clip at playhead.
  ClipModel? get activeGradingClip {
    final selected = selectedClip;
    if (selected != null && selected.type != ClipType.audio) {
      return selected;
    }
    return project.activeMainVideoClipAt(playheadSeconds) ??
        project.getTrack(TrackKind.mainVideo)?.firstClipOrNull;
  }

  EditorState copyWith({
    ProjectModel? project,
    EditorMode? mode,
    ColorDockTab? colorTab,
    ProVfxTool? activeProTool,
    double? playheadSeconds,
    bool? isPlaying,
    double? pixelsPerSecond,
    String? selectedClipId,
    bool clearSelectedClip = false,
    KeyframeProperty? selectedKeyframeProperty,
    bool? showWaveformScope,
    bool? isFullscreen,
    List<EditorSnapshotCommand>? undoStack,
    List<EditorSnapshotCommand>? redoStack,
    String? statusToast,
    bool clearToast = false,
  }) {
    return EditorState(
      project: project ?? this.project,
      mode: mode ?? this.mode,
      colorTab: colorTab ?? this.colorTab,
      activeProTool: activeProTool ?? this.activeProTool,
      playheadSeconds: playheadSeconds ?? this.playheadSeconds,
      isPlaying: isPlaying ?? this.isPlaying,
      pixelsPerSecond: pixelsPerSecond ?? this.pixelsPerSecond,
      selectedClipId:
          clearSelectedClip ? null : (selectedClipId ?? this.selectedClipId),
      selectedKeyframeProperty:
          selectedKeyframeProperty ?? this.selectedKeyframeProperty,
      showWaveformScope: showWaveformScope ?? this.showWaveformScope,
      isFullscreen: isFullscreen ?? this.isFullscreen,
      undoStack: undoStack ?? this.undoStack,
      redoStack: redoStack ?? this.redoStack,
      statusToast: clearToast ? null : (statusToast ?? this.statusToast),
    );
  }
}

final editorControllerProvider =
    StateNotifierProvider<EditorController, EditorState>(
  (ref) => EditorController(),
);

class EditorController extends StateNotifier<EditorState> {
  EditorController({ProjectModel? initialProject})
      : super(
          EditorState(
            project: initialProject ?? SampleProjectFactory.createDefaultProject(),
          ),
        );

  static const int _maxHistory = 60;
  final Uuid _uuid = const Uuid();
  Timer? _playbackTimer;
  String? _pendingDragBeforeJson;

  @override
  void dispose() {
    _playbackTimer?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Mode & Navigation
  // ---------------------------------------------------------------------------

  void setMode(EditorMode mode) {
    state = state.copyWith(mode: mode, clearToast: true);
  }

  void setColorTab(ColorDockTab tab) {
    state = state.copyWith(colorTab: tab, clearToast: true);
  }

  void setProVfxTool(ProVfxTool tool) {
    state = state.copyWith(activeProTool: tool, clearToast: true);
  }

  void setSelectedKeyframeProperty(KeyframeProperty property) {
    state = state.copyWith(selectedKeyframeProperty: property);
  }

  void toggleWaveformScope() {
    state = state.copyWith(showWaveformScope: !state.showWaveformScope);
  }

  void toggleFullscreen() {
    state = state.copyWith(isFullscreen: !state.isFullscreen);
  }

  void clearToast() {
    if (state.statusToast != null) {
      state = state.copyWith(clearToast: true);
    }
  }

  // ---------------------------------------------------------------------------
  // Project Header Controls
  // ---------------------------------------------------------------------------

  void renameProject(String newTitle) {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty || trimmed == state.project.title) return;
    _commitMutation(
      'Rename Project',
      (p) => p.copyWith(title: trimmed),
    );
  }

  void setResolutionPreset(ResolutionPreset preset) {
    if (preset == state.project.resolutionPreset) return;
    _commitMutation(
      'Change Resolution',
      (p) => p.copyWith(resolutionPreset: preset),
      toast: 'Output set to ${preset.badgeLabel}',
    );
  }

  void toggleAspectRatio() {
    final next = state.project.aspectRatio == AspectRatioMode.landscape16x9
        ? AspectRatioMode.portrait9x16
        : AspectRatioMode.landscape16x9;
    _commitMutation(
      'Toggle Aspect Ratio',
      (p) => p.copyWith(aspectRatio: next),
      toast: 'Canvas aspect switched to ${next.label}',
    );
  }

  // ---------------------------------------------------------------------------
  // Playback & Timeline Navigation
  // ---------------------------------------------------------------------------

  void seek(double seconds) {
    final maxDur = state.project.totalDurationSeconds;
    final clamped = seconds.clamp(0.0, maxDur);
    state = state.copyWith(playheadSeconds: clamped);
  }

  void togglePlay() {
    if (state.isPlaying) {
      _stopPlayback();
    } else {
      _startPlayback();
    }
  }

  void _startPlayback() {
    _playbackTimer?.cancel();
    if (state.playheadSeconds >= state.project.totalDurationSeconds - 0.05) {
      state = state.copyWith(playheadSeconds: 0.0);
    }
    state = state.copyWith(isPlaying: true);
    const tick = Duration(milliseconds: 33);
    _playbackTimer = Timer.periodic(tick, (_) {
      final activeMain =
          state.project.activeMainVideoClipAt(state.playheadSeconds);
      final speed = activeMain?.speed ?? 1.0;
      final next = state.playheadSeconds + (0.033 * speed);
      if (next >= state.project.totalDurationSeconds) {
        state = state.copyWith(playheadSeconds: 0.0);
      } else {
        state = state.copyWith(playheadSeconds: next);
      }
    });
  }

  void _stopPlayback() {
    _playbackTimer?.cancel();
    _playbackTimer = null;
    state = state.copyWith(isPlaying: false);
  }

  void setPixelsPerSecond(double value) {
    state = state.copyWith(pixelsPerSecond: value.clamp(24.0, 220.0));
  }

  void selectClip(String? clipId) {
    state = state.copyWith(
      selectedClipId: clipId,
      clearSelectedClip: clipId == null,
      clearToast: true,
    );
  }

  void toggleTrackMute(String trackId) {
    _commitMutation('Toggle Track Mute', (project) {
      final tracks = project.tracks
          .map((t) => t.id == trackId ? t.copyWith(isMuted: !t.isMuted) : t)
          .toList();
      return project.copyWith(tracks: tracks);
    });
  }

  void toggleTrackLock(String trackId) {
    _commitMutation('Toggle Track Lock', (project) {
      final tracks = project.tracks
          .map((t) => t.id == trackId ? t.copyWith(isLocked: !t.isLocked) : t)
          .toList();
      return project.copyWith(tracks: tracks);
    });
  }

  // ---------------------------------------------------------------------------
  // Undo / Redo Command History
  // ---------------------------------------------------------------------------

  void beginDragSession() {
    _pendingDragBeforeJson ??= state.project.toJsonString();
  }

  void commitDragSession(String label) {
    final beforeJson = _pendingDragBeforeJson;
    _pendingDragBeforeJson = null;
    if (beforeJson == null) return;
    final afterJson = state.project.toJsonString();
    if (beforeJson == afterJson) return;
    _pushHistory(
      EditorSnapshotCommand(
        label: label,
        beforeJson: beforeJson,
        afterJson: afterJson,
        playheadSeconds: state.playheadSeconds,
        selectedClipId: state.selectedClipId,
      ),
    );
  }

  void undo() {
    if (!state.canUndo) return;
    final cmd = state.undoStack.last;
    final remainingUndo =
        state.undoStack.sublist(0, state.undoStack.length - 1);
    final updatedRedo = [...state.redoStack, cmd];
    final restored = cmd.restoreBefore();
    state = state.copyWith(
      project: restored,
      undoStack: remainingUndo,
      redoStack: updatedRedo,
      playheadSeconds:
          cmd.playheadSeconds.clamp(0.0, restored.totalDurationSeconds),
      selectedClipId: cmd.selectedClipId,
      statusToast: 'Undo: ${cmd.label}',
    );
  }

  void redo() {
    if (!state.canRedo) return;
    final cmd = state.redoStack.last;
    final remainingRedo =
        state.redoStack.sublist(0, state.redoStack.length - 1);
    final updatedUndo = [...state.undoStack, cmd];
    final restored = cmd.restoreAfter();
    state = state.copyWith(
      project: restored,
      undoStack: updatedUndo,
      redoStack: remainingRedo,
      playheadSeconds:
          cmd.playheadSeconds.clamp(0.0, restored.totalDurationSeconds),
      selectedClipId: cmd.selectedClipId,
      statusToast: 'Redo: ${cmd.label}',
    );
  }

  void _commitMutation(
    String label,
    ProjectModel Function(ProjectModel current) transform, {
    String? toast,
    String? nextSelectedClipId,
  }) {
    final beforeJson = state.project.toJsonString();
    final updated = transform(state.project);
    final afterJson = updated.toJsonString();
    if (beforeJson == afterJson) return;

    final cmd = EditorSnapshotCommand(
      label: label,
      beforeJson: beforeJson,
      afterJson: afterJson,
      playheadSeconds: state.playheadSeconds,
      selectedClipId: state.selectedClipId,
    );
    _pushHistory(
      cmd,
      updatedProject: updated,
      toast: toast,
      nextSelectedClipId: nextSelectedClipId,
    );
  }

  void _pushHistory(
    EditorSnapshotCommand cmd, {
    ProjectModel? updatedProject,
    String? toast,
    String? nextSelectedClipId,
  }) {
    final nextUndo = [...state.undoStack, cmd];
    if (nextUndo.length > _maxHistory) {
      nextUndo.removeAt(0);
    }
    state = state.copyWith(
      project: updatedProject ?? state.project,
      undoStack: nextUndo,
      redoStack: const [],
      selectedClipId: nextSelectedClipId ?? state.selectedClipId,
      statusToast: toast,
      clearToast: toast == null,
    );
  }

  // ---------------------------------------------------------------------------
  // CUT Mode Actions (Split, Trim, Ripple Delete, Speed, AI, Captions, Text, PIP)
  // ---------------------------------------------------------------------------

  void splitAtPlayhead() {
    final t = state.playheadSeconds;
    // Prefer selected clip if playhead is inside it; otherwise split main V1 clip at playhead.
    ClipModel? target = state.selectedClip;
    if (target == null ||
        t <= target.startTimeSeconds + 0.15 ||
        t >= target.endTimeSeconds - 0.15) {
      target = state.project.activeMainVideoClipAt(t);
    }

    if (target == null ||
        t <= target.startTimeSeconds + 0.15 ||
        t >= target.endTimeSeconds - 0.15) {
      state = state.copyWith(
        statusToast: 'Move playhead inside a clip (>0.15s from edge) to Split',
      );
      return;
    }

    final splitClip = target;
    final splitOffset = t - splitClip.startTimeSeconds;
    final rightId = 'clip_${_uuid.v4().substring(0, 6)}';

    final leftClip = splitClip.copyWith(
      durationSeconds: splitOffset,
      keyframes: splitClip.keyframes
          .where((k) => k.timeOffsetSeconds <= splitOffset)
          .toList(),
    );

    final rightClip = splitClip.copyWith(
      id: rightId,
      name: '${splitClip.name} (pt2)',
      startTimeSeconds: t,
      sourceStartSeconds:
          splitClip.sourceStartSeconds + (splitOffset * splitClip.speed),
      durationSeconds: splitClip.durationSeconds - splitOffset,
      transitionIn: TransitionType.none,
      keyframes: splitClip.keyframes
          .where((k) => k.timeOffsetSeconds > splitOffset)
          .map(
            (k) => k.copyWith(
              timeOffsetSeconds: k.timeOffsetSeconds - splitOffset,
            ),
          )
          .toList(),
    );

    _commitMutation(
      'Split Clip',
      (project) {
        final tracks = project.tracks.map((track) {
          final idx = track.clips.indexWhere((c) => c.id == splitClip.id);
          if (idx == -1) return track;
          final nextClips = [...track.clips];
          nextClips.replaceRange(idx, idx + 1, [leftClip, rightClip]);
          return track.copyWith(clips: nextClips);
        }).toList();
        return project.copyWith(tracks: tracks);
      },
      nextSelectedClipId: rightId,
      toast: 'Split "${splitClip.name}" at playhead',
    );
  }

  /// Trims the left or right edge of [clipId] interactively during drag.
  /// Call [beginDragSession] on drag start and [commitDragSession] on drag end.
  void trimClipLeft(String clipId, double deltaSeconds) {
    final tracks = state.project.tracks.map((track) {
      if (track.isLocked) return track;
      final idx = track.clips.indexWhere((c) => c.id == clipId);
      if (idx == -1) return track;

      final clip = track.clips[idx];
      final prevEnd = idx > 0 ? track.clips[idx - 1].endTimeSeconds : 0.0;
      const minDur = 0.4;

      final maxAdvance = clip.durationSeconds - minDur;
      final maxRetract = math.min(
        clip.startTimeSeconds - prevEnd,
        clip.sourceStartSeconds / clip.speed,
      );
      final clampedDelta = deltaSeconds.clamp(-maxRetract, maxAdvance);
      if (clampedDelta.abs() < 0.0001) return track;

      final updated = clip.copyWith(
        startTimeSeconds: clip.startTimeSeconds + clampedDelta,
        durationSeconds: clip.durationSeconds - clampedDelta,
        sourceStartSeconds:
            clip.sourceStartSeconds + (clampedDelta * clip.speed),
      );
      final nextClips = [...track.clips];
      nextClips[idx] = updated;
      return track.copyWith(clips: nextClips);
    }).toList();

    state = state.copyWith(project: state.project.copyWith(tracks: tracks));
  }

  void trimClipRight(String clipId, double deltaSeconds) {
    final tracks = state.project.tracks.map((track) {
      if (track.isLocked) return track;
      final idx = track.clips.indexWhere((c) => c.id == clipId);
      if (idx == -1) return track;

      final clip = track.clips[idx];
      final nextStart = idx < track.clips.length - 1
          ? track.clips[idx + 1].startTimeSeconds
          : double.infinity;
      const minDur = 0.4;

      final maxExtendToNext = nextStart - clip.endTimeSeconds;
      final maxExtendToMedia = clip.maxTrimmedDuration - clip.durationSeconds;
      final maxDelta = math.min(maxExtendToNext, maxExtendToMedia);
      final minDelta = -(clip.durationSeconds - minDur);
      final clampedDelta = deltaSeconds.clamp(minDelta, math.max(minDelta, maxDelta));
      if (clampedDelta.abs() < 0.0001) return track;

      final updated = clip.copyWith(
        durationSeconds: clip.durationSeconds + clampedDelta,
      );
      final nextClips = [...track.clips];
      nextClips[idx] = updated;
      return track.copyWith(clips: nextClips);
    }).toList();

    state = state.copyWith(project: state.project.copyWith(tracks: tracks));
  }

  void rippleDeleteSelectedClip() {
    final target = state.selectedClip;
    if (target == null) {
      state = state.copyWith(statusToast: 'Select a clip to Ripple Delete');
      return;
    }

    String? nextSelection;
    _commitMutation(
      'Ripple Delete',
      (project) {
        final tracks = project.tracks.map((track) {
          final idx = track.clips.indexWhere((c) => c.id == target.id);
          if (idx == -1) return track;

          final removedDur = target.durationSeconds;
          final nextClips = <ClipModel>[];
          for (var i = 0; i < track.clips.length; i++) {
            if (i == idx) continue;
            final c = track.clips[i];
            if (i > idx) {
              nextClips.add(
                c.copyWith(
                  startTimeSeconds:
                      math.max(0.0, c.startTimeSeconds - removedDur),
                ),
              );
            } else {
              nextClips.add(c);
            }
          }
          if (nextClips.isNotEmpty) {
            nextSelection = nextClips[math.min(idx, nextClips.length - 1)].id;
          }
          return track.copyWith(clips: nextClips);
        }).toList();
        return project.copyWith(tracks: tracks);
      },
      nextSelectedClipId: nextSelection,
      toast: 'Ripple deleted "${target.name}"',
    );
  }

  void updateSelectedClipSpeed(double speed) {
    final target = state.selectedClip ?? state.activeGradingClip;
    if (target == null) return;
    final clampedSpeed = speed.clamp(0.25, 4.0);
    final ratio = target.speed / clampedSpeed;
    final newDuration = (target.durationSeconds * ratio).clamp(0.4, 120.0);

    _commitMutation(
      'Change Speed',
      (project) => _replaceClip(
        project,
        target.copyWith(
          speed: clampedSpeed,
          durationSeconds: newDuration,
        ),
      ),
      toast: 'Speed set to ${clampedSpeed.toStringAsFixed(2)}x',
    );
  }

  void toggleAiCutout() {
    final target = state.activeGradingClip;
    if (target == null) return;
    final nextVal = !target.hasAiCutout;
    _commitMutation(
      'AI Subject Cutout',
      (p) => _replaceClip(p, target.copyWith(hasAiCutout: nextVal)),
      toast: nextVal ? 'AI Cutout isolation active' : 'AI Cutout disabled',
    );
  }

  void toggleAutoCaptions() {
    final target = state.activeGradingClip;
    if (target == null) return;
    final nextVal = !target.hasAutoCaptions;
    final caption = target.captionText.isEmpty
        ? 'Cinematic sequence — frame calibrated'
        : target.captionText;
    _commitMutation(
      'Auto Captions',
      (p) => _replaceClip(
        p,
        target.copyWith(hasAutoCaptions: nextVal, captionText: caption),
      ),
      toast: nextVal ? 'Auto Captions enabled' : 'Auto Captions hidden',
    );
  }

  void addTextOverlay(String text) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;
    final id = 'clip_txt_${_uuid.v4().substring(0, 6)}';
    final start = state.playheadSeconds;
    final clip = ClipModel(
      id: id,
      name: 'Text: $cleaned',
      type: ClipType.text,
      startTimeSeconds: start,
      durationSeconds: 3.0,
      sourceDurationSeconds: 10.0,
      sampleStyle: SampleSceneStyle.cyberTitle,
      overlayText: cleaned,
      blendMode: BlendModeType.screen,
    );
    _commitMutation(
      'Add Text Overlay',
      (p) => _appendClipToTrack(p, TrackKind.overlay, clip),
      nextSelectedClipId: id,
      toast: 'Added text overlay "$cleaned"',
    );
  }

  void addPipOverlay() {
    final id = 'clip_pip_${_uuid.v4().substring(0, 6)}';
    final start = state.playheadSeconds;
    final clip = ClipModel(
      id: id,
      name: 'PIP_Cam_${DateTime.now().second}',
      type: ClipType.overlay,
      startTimeSeconds: start,
      durationSeconds: 3.2,
      sourceDurationSeconds: 10.0,
      sampleStyle: SampleSceneStyle.alpineDrone,
      keyframes: const [
        KeyframeModel(
          id: 'kf_pip_new_x',
          property: KeyframeProperty.positionX,
          timeOffsetSeconds: 0.0,
          value: -0.24,
        ),
        KeyframeModel(
          id: 'kf_pip_new_y',
          property: KeyframeProperty.positionY,
          timeOffsetSeconds: 0.0,
          value: -0.20,
        ),
        KeyframeModel(
          id: 'kf_pip_new_s',
          property: KeyframeProperty.scale,
          timeOffsetSeconds: 0.0,
          value: 0.35,
        ),
      ],
    );
    _commitMutation(
      'Add PIP Overlay',
      (p) => _appendClipToTrack(p, TrackKind.overlay, clip),
      nextSelectedClipId: id,
      toast: 'Added Picture-in-Picture layer on V2',
    );
  }

  void setSelectedTransition(TransitionType transition) {
    final target = state.activeGradingClip;
    if (target == null) return;
    _commitMutation(
      'Set Transition',
      (p) => _replaceClip(p, target.copyWith(transitionIn: transition)),
      toast: 'Transition: ${transition.label}',
    );
  }

  void addMediaClip({
    required String name,
    required TrackKind trackKind,
    String mediaPath = '',
    bool isSample = true,
    SampleSceneStyle sampleStyle = SampleSceneStyle.neonStreet,
    double durationSeconds = 4.0,
  }) {
    final track = state.project.getTrack(trackKind);
    var start = 0.0;
    if (track != null && track.clips.isNotEmpty) {
      start = track.clips
          .map((c) => c.endTimeSeconds)
          .reduce((a, b) => a > b ? a : b);
    }

    final id = 'clip_${_uuid.v4().substring(0, 6)}';
    final type = switch (trackKind) {
      TrackKind.overlay => ClipType.overlay,
      TrackKind.mainVideo => ClipType.video,
      TrackKind.audio => ClipType.audio,
    };

    final newClip = ClipModel(
      id: id,
      name: name,
      type: type,
      startTimeSeconds: start,
      durationSeconds: durationSeconds,
      sourceDurationSeconds: math.max(durationSeconds * 2.0, 12.0),
      mediaPath: mediaPath,
      isSample: isSample,
      sampleStyle: sampleStyle,
      waveformPeaks: type == ClipType.audio
          ? SampleProjectFactory.generateWaveformPeaks(80, seed: name.hashCode)
          : const [],
    );

    _commitMutation(
      'Import Media',
      (p) => _appendClipToTrack(p, trackKind, newClip),
      nextSelectedClipId: id,
      toast: 'Added "$name" to ${track?.label ?? 'Timeline'}',
    );
  }

  // ---------------------------------------------------------------------------
  // COLOR Mode Actions (Real-Time 60fps Grade Updates)
  // ---------------------------------------------------------------------------

  void updateActiveColorGrade(
    ColorGradeModel Function(ColorGradeModel current) updater, {
    bool commitImmediately = false,
    String commitLabel = 'Color Grade',
  }) {
    final target = state.activeGradingClip;
    if (target == null) return;

    final nextGrade = updater(target.colorGrade);
    if (commitImmediately) {
      _commitMutation(
        commitLabel,
        (p) => _replaceClip(p, target.copyWith(colorGrade: nextGrade)),
      );
    } else {
      final updatedProject =
          _replaceClip(state.project, target.copyWith(colorGrade: nextGrade));
      state = state.copyWith(project: updatedProject);
    }
  }

  void resetAllColorGrading() {
    final target = state.activeGradingClip;
    if (target == null) return;
    _commitMutation(
      'Reset Color Grade',
      (p) =>
          _replaceClip(p, target.copyWith(colorGrade: ColorGradeModel.neutral)),
      toast: 'Color grade reset to neutral',
    );
  }

  // ---------------------------------------------------------------------------
  // PRO / VFX Mode Actions (Keyframes, Speed Graph, Mask, Track, Blend, Audio)
  // ---------------------------------------------------------------------------

  void addKeyframeAtPlayhead(KeyframeProperty property, double value) {
    final target = state.activeGradingClip;
    if (target == null) return;
    final localTime =
        (state.playheadSeconds - target.startTimeSeconds).clamp(0.0, target.durationSeconds);

    final existingIdx = target.keyframes.indexWhere(
      (k) =>
          k.property == property &&
          (k.timeOffsetSeconds - localTime).abs() < 0.08,
    );

    final nextKeyframes = [...target.keyframes];
    if (existingIdx != -1) {
      nextKeyframes[existingIdx] =
          nextKeyframes[existingIdx].copyWith(value: value);
    } else {
      nextKeyframes.add(
        KeyframeModel(
          id: 'kf_${_uuid.v4().substring(0, 6)}',
          property: property,
          timeOffsetSeconds: localTime,
          value: value,
        ),
      );
      nextKeyframes.sort(
        (a, b) => a.timeOffsetSeconds.compareTo(b.timeOffsetSeconds),
      );
    }

    _commitMutation(
      'Set ${property.label} Keyframe',
      (p) => _replaceClip(p, target.copyWith(keyframes: nextKeyframes)),
      toast: 'Keyframe ${property.label}: ${value.toStringAsFixed(2)}',
    );
  }

  void deleteKeyframe(String keyframeId) {
    final target = state.activeGradingClip;
    if (target == null) return;
    _commitMutation(
      'Delete Keyframe',
      (p) => _replaceClip(
        p,
        target.copyWith(
          keyframes:
              target.keyframes.where((k) => k.id != keyframeId).toList(),
        ),
      ),
    );
  }

  void updateSpeedCurvePoint(int index, double speedValue) {
    final target = state.activeGradingClip;
    if (target == null || index < 0 || index >= target.speedCurvePoints.length) {
      return;
    }
    final nextPoints = [...target.speedCurvePoints];
    nextPoints[index] = speedValue.clamp(0.25, 3.0);
    final avgSpeed =
        nextPoints.reduce((a, b) => a + b) / nextPoints.length;

    final updated = _replaceClip(
      state.project,
      target.copyWith(speedCurvePoints: nextPoints, speed: avgSpeed),
    );
    state = state.copyWith(project: updated);
  }

  void togglePenMask() {
    final target = state.activeGradingClip;
    if (target == null) return;
    final next = !target.maskEnabled;
    _commitMutation(
      'Toggle Pen Mask',
      (p) => _replaceClip(p, target.copyWith(maskEnabled: next)),
      toast: next ? 'Bezier Pen Mask enabled' : 'Pen Mask disabled',
    );
  }

  void updateMaskFeather(double feather) {
    final target = state.activeGradingClip;
    if (target == null) return;
    state = state.copyWith(
      project: _replaceClip(
        state.project,
        target.copyWith(maskFeather: feather.clamp(0.0, 1.0)),
      ),
    );
  }

  void toggleMotionTrack() {
    final target = state.activeGradingClip;
    if (target == null) return;
    final next = !target.motionTracked;
    _commitMutation(
      'Motion Tracking',
      (p) => _replaceClip(p, target.copyWith(motionTracked: next)),
      toast: next ? 'Planar 2D Motion Track locked' : 'Motion Track cleared',
    );
  }

  void setBlendMode(BlendModeType mode) {
    final target = state.activeGradingClip;
    if (target == null) return;
    _commitMutation(
      'Change Blend Mode',
      (p) => _replaceClip(p, target.copyWith(blendMode: mode)),
      toast: 'Blend Mode: ${mode.label}',
    );
  }

  void setAudioEqPreset(String preset) {
    final audioClip = _targetAudioClip();
    if (audioClip == null) return;
    _commitMutation(
      'Audio EQ Preset',
      (p) => _replaceClip(p, audioClip.copyWith(audioEqPreset: preset)),
      toast: 'Audio EQ: $preset',
    );
  }

  void updateVoiceDenoise(double amount) {
    final audioClip = _targetAudioClip();
    if (audioClip == null) return;
    state = state.copyWith(
      project: _replaceClip(
        state.project,
        audioClip.copyWith(voiceDenoiseAmount: amount.clamp(0.0, 1.0)),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Internal Immutable Helpers
  // ---------------------------------------------------------------------------

  ClipModel? _targetAudioClip() {
    final selected = state.selectedClip;
    if (selected != null && selected.type == ClipType.audio) {
      return selected;
    }
    return state.project.getTrack(TrackKind.audio)?.firstClipOrNull;
  }

  ProjectModel _replaceClip(ProjectModel project, ClipModel updatedClip) {
    final tracks = project.tracks.map((track) {
      final idx = track.clips.indexWhere((c) => c.id == updatedClip.id);
      if (idx == -1) return track;
      final nextClips = [...track.clips];
      nextClips[idx] = updatedClip;
      return track.copyWith(clips: nextClips);
    }).toList();
    return project.copyWith(tracks: tracks);
  }

  ProjectModel _appendClipToTrack(
    ProjectModel project,
    TrackKind kind,
    ClipModel clip,
  ) {
    final tracks = project.tracks.map((track) {
      if (track.kind != kind) return track;
      final next = [...track.clips, clip]
        ..sort((a, b) => a.startTimeSeconds.compareTo(b.startTimeSeconds));
      return track.copyWith(clips: next);
    }).toList();
    return project.copyWith(tracks: tracks);
  }
}
