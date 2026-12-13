import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/editor_controller.dart';
import '../../core/theme/studio_theme.dart';
import '../../data/models/clip_model.dart';
import '../../data/models/keyframe_model.dart';
import '../../data/models/track_model.dart';

/// Contextual bottom dock for PRO / VFX mode:
/// Keyframe (diamond markers for position/scale/opacity), Speed Graph,
/// Pen Mask, Motion Track, Blend Mode, Audio EQ, and Voice De-Noise.
class ProVfxToolDock extends ConsumerWidget {
  const ProVfxToolDock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final controller = ref.read(editorControllerProvider.notifier);
    final activeClip = state.activeGradingClip;
    final audioClip = (state.selectedClip?.type == ClipType.audio)
        ? state.selectedClip
        : state.project.getTrack(TrackKind.audio)?.firstClipOrNull;

    return Container(
      color: StudioTheme.panelSurface,
      child: Column(
        children: [
          // Horizontal Pro/VFX Tool Strip
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              children: ProVfxTool.values.map((tool) {
                final selected = state.activeProTool == tool;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    avatar: Icon(
                      _toolIcon(tool),
                      size: 14,
                      color: selected
                          ? Colors.white
                          : StudioTheme.amberGold,
                    ),
                    label: Text(
                      tool.label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? Colors.white
                            : StudioTheme.textSecondary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: StudioTheme.crimsonRed,
                    backgroundColor: StudioTheme.panelElevated,
                    side: BorderSide(
                      color: selected
                          ? StudioTheme.crimsonRed
                          : StudioTheme.panelBorder,
                    ),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => controller.setProVfxTool(tool),
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1, color: StudioTheme.panelBorder),
          // Active Pro/VFX Inspector
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: switch (state.activeProTool) {
                ProVfxTool.keyframe => _KeyframeInspector(
                    clip: activeClip,
                    playheadSeconds: state.playheadSeconds,
                    selectedProperty: state.selectedKeyframeProperty,
                    onSelectProperty: controller.setSelectedKeyframeProperty,
                    onSetKeyframe: controller.addKeyframeAtPlayhead,
                    onDeleteKeyframe: controller.deleteKeyframe,
                  ),
                ProVfxTool.speedGraph => _SpeedGraphInspector(
                    clip: activeClip,
                    onDragStart: controller.beginDragSession,
                    onUpdatePoint: controller.updateSpeedCurvePoint,
                    onDragEnd: () =>
                        controller.commitDragSession('Speed Graph'),
                  ),
                ProVfxTool.penMask => _PenMaskInspector(
                    clip: activeClip,
                    onToggleMask: controller.togglePenMask,
                    onDragStart: controller.beginDragSession,
                    onFeatherChanged: controller.updateMaskFeather,
                    onDragEnd: () =>
                        controller.commitDragSession('Mask Feather'),
                  ),
                ProVfxTool.motionTrack => _MotionTrackInspector(
                    clip: activeClip,
                    onToggle: controller.toggleMotionTrack,
                  ),
                ProVfxTool.blendMode => _BlendModeInspector(
                    clip: activeClip,
                    onSelected: controller.setBlendMode,
                  ),
                ProVfxTool.audioEq => _AudioEqInspector(
                    audioClip: audioClip,
                    onSelectPreset: controller.setAudioEqPreset,
                  ),
                ProVfxTool.voiceDenoise => _VoiceDenoiseInspector(
                    audioClip: audioClip,
                    onDragStart: controller.beginDragSession,
                    onChanged: controller.updateVoiceDenoise,
                    onDragEnd: () =>
                        controller.commitDragSession('Voice De-Noise'),
                  ),
              },
            ),
          ),
        ],
      ),
    );
  }

  IconData _toolIcon(ProVfxTool tool) {
    return switch (tool) {
      ProVfxTool.keyframe => Icons.diamond_outlined,
      ProVfxTool.speedGraph => Icons.timeline_rounded,
      ProVfxTool.penMask => Icons.draw_rounded,
      ProVfxTool.motionTrack => Icons.track_changes_rounded,
      ProVfxTool.blendMode => Icons.layers_rounded,
      ProVfxTool.audioEq => Icons.equalizer_rounded,
      ProVfxTool.voiceDenoise => Icons.noise_control_off_rounded,
    };
  }
}

class _KeyframeInspector extends StatelessWidget {
  const _KeyframeInspector({
    required this.clip,
    required this.playheadSeconds,
    required this.selectedProperty,
    required this.onSelectProperty,
    required this.onSetKeyframe,
    required this.onDeleteKeyframe,
  });

  final ClipModel? clip;
  final double playheadSeconds;
  final KeyframeProperty selectedProperty;
  final ValueChanged<KeyframeProperty> onSelectProperty;
  final void Function(KeyframeProperty, double) onSetKeyframe;
  final ValueChanged<String> onDeleteKeyframe;

  @override
  Widget build(BuildContext context) {
    if (clip == null) {
      return const Center(child: Text('Select a clip to edit keyframes'));
    }

    final localTime =
        (playheadSeconds - clip!.startTimeSeconds).clamp(0.0, clip!.durationSeconds);
    final currentVal = KeyframeModel.evaluate(
        clip!.keyframes, selectedProperty, localTime);

    final (minV, maxV) = switch (selectedProperty) {
      KeyframeProperty.positionX => (-0.5, 0.5),
      KeyframeProperty.positionY => (-0.5, 0.5),
      KeyframeProperty.scale => (0.2, 2.5),
      KeyframeProperty.opacity => (0.0, 1.0),
    };

    final propKeyframes = clip!.keyframes
        .where((k) => k.property == selectedProperty)
        .toList();

    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: KeyframeProperty.values.map((prop) {
                  final active = prop == selectedProperty;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => onSelectProperty(prop),
                      borderRadius: BorderRadius.circular(5),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: active
                              ? StudioTheme.amberGold.withValues(alpha: 0.2)
                              : StudioTheme.panelElevated,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: active
                                ? StudioTheme.amberGold
                                : StudioTheme.panelBorder,
                          ),
                        ),
                        child: Text(
                          prop.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? StudioTheme.amberGold
                                : StudioTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: currentVal.clamp(minV, maxV),
                      min: minV,
                      max: maxV,
                      onChanged: (v) => onSetKeyframe(selectedProperty, v),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      currentVal.toStringAsFixed(2),
                      textAlign: TextAlign.right,
                      style: StudioTheme.tabularMono.copyWith(
                        fontSize: 11,
                        color: StudioTheme.amberGold,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () => onSetKeyframe(selectedProperty, currentVal),
              style: FilledButton.styleFrom(
                backgroundColor: StudioTheme.amberGold,
                foregroundColor: Colors.black,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.diamond_rounded, size: 14),
              label: Text(
                'Key (${propKeyframes.length})',
                style:
                    const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
              ),
            ),
            if (propKeyframes.isNotEmpty)
              TextButton(
                onPressed: () => onDeleteKeyframe(propKeyframes.last.id),
                style: TextButton.styleFrom(
                  foregroundColor: StudioTheme.textSecondary,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Remove Last', style: TextStyle(fontSize: 10)),
              ),
          ],
        ),
      ],
    );
  }
}

class _SpeedGraphInspector extends StatelessWidget {
  const _SpeedGraphInspector({
    required this.clip,
    required this.onDragStart,
    required this.onUpdatePoint,
    required this.onDragEnd,
  });

  final ClipModel? clip;
  final VoidCallback onDragStart;
  final void Function(int index, double value) onUpdatePoint;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final points = clip?.speedCurvePoints ?? const [1.0, 1.0, 1.0, 1.0];
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 64,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: StudioTheme.scaffoldBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: StudioTheme.panelBorder),
            ),
            child: CustomPaint(
              painter: _SpeedCurvePainter(points: points),
              size: Size.infinite,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 140,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'AVG ${(clip?.speed ?? 1.0).toStringAsFixed(2)}x',
                style: StudioTheme.tabularMono.copyWith(
                  fontSize: 10.5,
                  color: StudioTheme.amberGold,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Slider(
                value: points.length > 1 ? points[1].clamp(0.25, 3.0) : 1.0,
                min: 0.25,
                max: 3.0,
                onChangeStart: (_) => onDragStart(),
                onChanged: (v) => onUpdatePoint(1, v),
                onChangeEnd: (_) => onDragEnd(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SpeedCurvePainter extends CustomPainter {
  _SpeedCurvePainter({required this.points});
  final List<double> points;

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height * 0.6;
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = StudioTheme.panelBorder
        ..strokeWidth = 0.8,
    );

    if (points.isEmpty) return;
    final path = Path();
    final coords = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * size.width;
      final norm = ((points[i] - 0.25) / 2.75).clamp(0.0, 1.0);
      final y = size.height * (1.0 - norm);
      coords.add(Offset(x, y));
    }
    path.moveTo(coords.first.dx, coords.first.dy);
    for (var i = 0; i < coords.length - 1; i++) {
      final p0 = coords[i];
      final p1 = coords[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      path.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = StudioTheme.tealWaveform
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    for (final c in coords) {
      canvas.drawCircle(c, 4.0, Paint()..color = StudioTheme.amberGold);
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedCurvePainter oldDelegate) =>
      oldDelegate.points != points;
}

class _PenMaskInspector extends StatelessWidget {
  const _PenMaskInspector({
    required this.clip,
    required this.onToggleMask,
    required this.onDragStart,
    required this.onFeatherChanged,
    required this.onDragEnd,
  });

  final ClipModel? clip;
  final VoidCallback onToggleMask;
  final VoidCallback onDragStart;
  final ValueChanged<double> onFeatherChanged;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final enabled = clip?.maskEnabled ?? false;
    final feather = clip?.maskFeather ?? 0.25;
    return Row(
      children: [
        FilledButton.icon(
          onPressed: onToggleMask,
          style: FilledButton.styleFrom(
            backgroundColor:
                enabled ? StudioTheme.amberGold : StudioTheme.panelElevated,
            foregroundColor: enabled ? Colors.black : StudioTheme.textPrimary,
          ),
          icon: const Icon(Icons.draw_rounded, size: 15),
          label: Text(
            enabled ? 'Mask Active' : 'Enable Pen Mask',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 14),
        const Text(
          'FEATHER',
          style: TextStyle(fontSize: 10, color: StudioTheme.textSecondary),
        ),
        Expanded(
          child: Slider(
            value: feather.clamp(0.0, 1.0),
            onChangeStart: (_) => onDragStart(),
            onChanged: onFeatherChanged,
            onChangeEnd: (_) => onDragEnd(),
          ),
        ),
        Text(
          '${(feather * 100).round()}%',
          style: StudioTheme.tabularMono.copyWith(fontSize: 11),
        ),
      ],
    );
  }
}

class _MotionTrackInspector extends StatelessWidget {
  const _MotionTrackInspector({
    required this.clip,
    required this.onToggle,
  });

  final ClipModel? clip;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final tracked = clip?.motionTracked ?? false;
    return Row(
      children: [
        FilledButton.icon(
          onPressed: onToggle,
          style: FilledButton.styleFrom(
            backgroundColor:
                tracked ? StudioTheme.tealWaveform : StudioTheme.crimsonRed,
            foregroundColor: tracked ? Colors.black : Colors.white,
          ),
          icon: const Icon(Icons.track_changes_rounded, size: 16),
          label: Text(
            tracked ? 'Planar Track Locked' : 'Start 2D Motion Track',
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            tracked
                ? 'Tracking reticle anchored to optical flow target.'
                : 'Locks overlay text or masks onto moving subject.',
            style: const TextStyle(
              fontSize: 11,
              color: StudioTheme.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _BlendModeInspector extends StatelessWidget {
  const _BlendModeInspector({
    required this.clip,
    required this.onSelected,
  });

  final ClipModel? clip;
  final ValueChanged<BlendModeType> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = clip?.blendMode ?? BlendModeType.normal;
    return ListView(
      scrollDirection: Axis.horizontal,
      children: BlendModeType.values.map((mode) {
        final selected = mode == current;
        return Padding(
          padding: const EdgeInsets.only(right: 8, top: 14, bottom: 14),
          child: ChoiceChip(
            label: Text(
              mode.label,
              style: TextStyle(
                fontSize: 11,
                color: selected ? Colors.black : StudioTheme.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            selected: selected,
            selectedColor: StudioTheme.amberGold,
            backgroundColor: StudioTheme.panelElevated,
            onSelected: (_) => onSelected(mode),
          ),
        );
      }).toList(),
    );
  }
}

class _AudioEqInspector extends StatelessWidget {
  const _AudioEqInspector({
    required this.audioClip,
    required this.onSelectPreset,
  });

  final ClipModel? audioClip;
  final ValueChanged<String> onSelectPreset;

  static const _presets = [
    'Studio Flat',
    'Warm Cinema',
    'Dialogue Crisp',
    'Sub Bass Boost',
  ];

  @override
  Widget build(BuildContext context) {
    final current = audioClip?.audioEqPreset ?? 'Studio Flat';
    return ListView(
      scrollDirection: Axis.horizontal,
      children: _presets.map((preset) {
        final selected = preset == current;
        return Padding(
          padding: const EdgeInsets.only(right: 8, top: 14, bottom: 14),
          child: ChoiceChip(
            label: Text(
              preset,
              style: TextStyle(
                fontSize: 11,
                color: selected ? Colors.black : StudioTheme.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            selected: selected,
            selectedColor: StudioTheme.tealWaveform,
            backgroundColor: StudioTheme.panelElevated,
            onSelected: (_) => onSelectPreset(preset),
          ),
        );
      }).toList(),
    );
  }
}

class _VoiceDenoiseInspector extends StatelessWidget {
  const _VoiceDenoiseInspector({
    required this.audioClip,
    required this.onDragStart,
    required this.onChanged,
    required this.onDragEnd,
  });

  final ClipModel? audioClip;
  final VoidCallback onDragStart;
  final ValueChanged<double> onChanged;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final amt = audioClip?.voiceDenoiseAmount ?? 0.0;
    return Row(
      children: [
        const Icon(Icons.noise_control_off_rounded,
            color: StudioTheme.tealWaveform, size: 18),
        const SizedBox(width: 8),
        const Text(
          'VOICE DE-NOISE',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: StudioTheme.textSecondary,
          ),
        ),
        Expanded(
          child: Slider(
            value: amt.clamp(0.0, 1.0),
            activeColor: StudioTheme.tealWaveform,
            onChangeStart: (_) => onDragStart(),
            onChanged: onChanged,
            onChangeEnd: (_) => onDragEnd(),
          ),
        ),
        Text(
          '${(amt * 100).round()}%',
          style: StudioTheme.tabularMono.copyWith(
            fontSize: 11,
            color: StudioTheme.tealWaveform,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
