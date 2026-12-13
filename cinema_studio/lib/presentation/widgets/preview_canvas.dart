import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/editor_controller.dart';
import '../../core/engine/hald_lut_generator.dart';
import '../../core/engine/sample_frame_renderer.dart';
import '../../core/theme/studio_theme.dart';
import '../../core/utils/timecode_formatter.dart';
import '../../data/models/clip_model.dart';
import '../../data/models/color_grade_model.dart';
import '../../data/models/keyframe_model.dart';
import '../../data/models/project_model.dart';
import 'waveform_scope_overlay.dart';

/// Responsive 16:9 / 9:16 cinema preview viewport wrapped in a 1x–5x `InteractiveViewer`,
/// driven by `shaders/cinema_grade.frag` (`FragmentProgram`) with live keyframed overlays
/// and bottom transport/scope overlay controls.
class PreviewCanvas extends ConsumerStatefulWidget {
  const PreviewCanvas({super.key});

  @override
  ConsumerState<PreviewCanvas> createState() => _PreviewCanvasState();
}

class _PreviewCanvasState extends ConsumerState<PreviewCanvas> {
  ui.FragmentProgram? _program;
  ui.Image? _lutImage;
  LutPreset? _loadedLutPreset;

  ui.Image? _frameImage;
  Uint8List? _frameRgba;
  String? _lastFrameKey;

  final TransformationController _zoomController = TransformationController();

  @override
  void initState() {
    super.initState();
    _initShaderAndLuts();
  }

  @override
  void dispose() {
    _zoomController.dispose();
    super.dispose();
  }

  Future<void> _initShaderAndLuts() async {
    try {
      final program =
          await ui.FragmentProgram.fromAsset('shaders/cinema_grade.frag');
      final lut = await HaldLutGenerator.getLutImage(LutPreset.none);
      if (mounted) {
        setState(() {
          _program = program;
          _lutImage = lut;
          _loadedLutPreset = LutPreset.none;
        });
      }
      unawaited(HaldLutGenerator.warmUpAll());
    } catch (_) {
      // Fallback path stays active if FragmentProgram is unavailable on an older web target.
    }
  }

  Future<void> _syncFrameAndLut(ClipModel? clip, double playhead) async {
    final targetPreset = clip?.colorGrade.lutPreset ?? LutPreset.none;
    if (_loadedLutPreset != targetPreset) {
      _loadedLutPreset = targetPreset;
      final lut = await HaldLutGenerator.getLutImage(targetPreset);
      if (mounted) setState(() => _lutImage = lut);
    }

    final style = clip?.sampleStyle ?? SampleSceneStyle.neonStreet;
    final localTime = clip == null
        ? playhead
        : (playhead - clip.startTimeSeconds).clamp(0.0, clip.durationSeconds);
    final bucket = (localTime * 12).round();
    final key = '${style.name}_$bucket';
    if (_lastFrameKey == key) return;
    _lastFrameKey = key;

    final frame = await SampleFrameRenderer.getSampleFrame(style, localTime);
    final rgba = await SampleFrameRenderer.extractRgbaBytes(frame);
    if (mounted) {
      setState(() {
        _frameImage = frame;
        _frameRgba = rgba;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorControllerProvider);
    final controller = ref.read(editorControllerProvider.notifier);

    final mainClip = state.project.activeMainVideoClipAt(state.playheadSeconds);
    final displayClip = mainClip ?? state.activeGradingClip;
    final overlays = state.project.activeOverlayClipsAt(state.playheadSeconds);
    final grade = displayClip?.colorGrade ?? ColorGradeModel.neutral;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncFrameAndLut(displayClip, state.playheadSeconds);
    });

    final localTime = displayClip == null
        ? 0.0
        : (state.playheadSeconds - displayClip.startTimeSeconds)
            .clamp(0.0, displayClip.durationSeconds);
    final mainPosX = displayClip == null
        ? 0.0
        : KeyframeModel.evaluate(
            displayClip.keyframes, KeyframeProperty.positionX, localTime);
    final mainPosY = displayClip == null
        ? 0.0
        : KeyframeModel.evaluate(
            displayClip.keyframes, KeyframeProperty.positionY, localTime);
    final mainScale = displayClip == null
        ? 1.0
        : KeyframeModel.evaluate(
            displayClip.keyframes, KeyframeProperty.scale, localTime);
    final mainOpacity = displayClip == null
        ? 1.0
        : KeyframeModel.evaluate(
            displayClip.keyframes, KeyframeProperty.opacity, localTime);

    return Container(
      color: const Color(0xFF070709),
      child: Stack(
        children: [
          // Main InteractiveViewer (pinch-to-zoom up to 5x)
          Positioned.fill(
            bottom: 42,
            child: Center(
              child: InteractiveViewer(
                transformationController: _zoomController,
                minScale: 1.0,
                maxScale: 5.0,
                boundaryMargin: const EdgeInsets.all(40),
                child: AspectRatio(
                  aspectRatio: state.project.aspectRatio.ratio,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Graded main clip through GLSL FragmentShader
                        Opacity(
                          opacity: mainOpacity.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(mainPosX * 120, mainPosY * 80),
                            child: Transform.scale(
                              scale: mainScale.clamp(0.2, 4.0),
                              child: _GradedShaderFrame(
                                program: _program,
                                frameImage: _frameImage,
                                lutImage: _lutImage,
                                grade: grade,
                                hasAiCutout: displayClip?.hasAiCutout ?? false,
                                maskEnabled: displayClip?.maskEnabled ?? false,
                                maskFeather: displayClip?.maskFeather ?? 0.25,
                              ),
                            ),
                          ),
                        ),

                        // V2 Overlay & Text Layers with Keyframe Interpolation
                        for (final ov in overlays)
                          _OverlayLayerWidget(
                            clip: ov,
                            playheadSeconds: state.playheadSeconds,
                          ),

                        // Motion tracking HUD reticle when active
                        if (displayClip?.motionTracked ?? false)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _MotionTrackReticlePainter(
                                  time: state.playheadSeconds,
                                ),
                              ),
                            ),
                          ),

                        // Auto Captions overlay
                        if ((displayClip?.hasAutoCaptions ?? false) &&
                            (displayClip?.captionText.isNotEmpty ?? false))
                          Positioned(
                            left: 16,
                            right: 16,
                            bottom: 12,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  displayClip!.captionText,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: StudioTheme.amberGold,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Live Waveform Scope Overlay (Color Mode only)
          if (state.mode == EditorMode.color && state.showWaveformScope)
            Positioned(
              top: 8,
              right: 8,
              child: WaveformScopeOverlay(
                rgbaPixels: _frameRgba,
                imageWidth: _frameImage?.width ?? 0,
                imageHeight: _frameImage?.height ?? 0,
                grade: grade,
              ),
            ),

          // Active clip badge top-left
          if (displayClip != null)
            Positioned(
              top: 8,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: StudioTheme.panelBorder.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: state.isPlaying
                            ? StudioTheme.crimsonRed
                            : StudioTheme.tealWaveform,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      displayClip.name,
                      style: const TextStyle(
                        fontSize: 10,
                        color: StudioTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (displayClip.colorGrade.lutPreset != LutPreset.none) ...[
                      const SizedBox(width: 6),
                      Text(
                        '• ${displayClip.colorGrade.lutPreset.label}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: StudioTheme.amberGold,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

          // Bottom Transport & Scope Bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 42,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: StudioTheme.scaffoldBg.withValues(alpha: 0.9),
                border: const Border(
                  top: BorderSide(color: StudioTheme.panelBorder, width: 0.6),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    '${TimecodeFormatter.format(state.playheadSeconds, fps: state.project.resolutionPreset.fps)} / '
                    '${TimecodeFormatter.format(state.project.totalDurationSeconds, fps: state.project.resolutionPreset.fps)}',
                    style: StudioTheme.tabularMono.copyWith(
                      fontSize: 11.5,
                      color: StudioTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  // Play / Pause toggle
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: controller.togglePlay,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: state.isPlaying
                            ? StudioTheme.crimsonRed
                            : StudioTheme.panelElevated,
                        border: Border.all(
                          color: state.isPlaying
                              ? StudioTheme.crimsonRed
                              : StudioTheme.panelBorder,
                        ),
                      ),
                      child: Icon(
                        state.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 19,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const Spacer(),
                  // Aspect ratio toggle pill (16:9 / 9:16)
                  InkWell(
                    borderRadius: BorderRadius.circular(5),
                    onTap: controller.toggleAspectRatio,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: StudioTheme.panelElevated,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: StudioTheme.panelBorder),
                      ),
                      child: Text(
                        state.project.aspectRatio.label,
                        style: StudioTheme.tabularMono.copyWith(
                          fontSize: 10.5,
                          color: StudioTheme.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Waveform Scope toggle visible ONLY in Color Mode
                  if (state.mode == EditorMode.color) ...[
                    IconButton(
                      tooltip: 'Toggle Waveform Scope',
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.toggleWaveformScope,
                      icon: Icon(
                        Icons.show_chart_rounded,
                        size: 19,
                        color: state.showWaveformScope
                            ? StudioTheme.tealWaveform
                            : StudioTheme.textSecondary,
                      ),
                    ),
                  ],
                  // Reset zoom button if zoomed in, plus Fullscreen toggle
                  IconButton(
                    tooltip: state.isFullscreen
                        ? 'Exit Fullscreen'
                        : 'Fullscreen Preview',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      _zoomController.value = Matrix4.identity();
                      controller.toggleFullscreen();
                    },
                    icon: Icon(
                      state.isFullscreen
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                      size: 20,
                      color: StudioTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GradedShaderFrame extends StatelessWidget {
  const _GradedShaderFrame({
    required this.program,
    required this.frameImage,
    required this.lutImage,
    required this.grade,
    required this.hasAiCutout,
    required this.maskEnabled,
    required this.maskFeather,
  });

  final ui.FragmentProgram? program;
  final ui.Image? frameImage;
  final ui.Image? lutImage;
  final ColorGradeModel grade;
  final bool hasAiCutout;
  final bool maskEnabled;
  final double maskFeather;

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (program != null && frameImage != null && lutImage != null) {
      content = CustomPaint(
        painter: _CinemaShaderPainter(
          program: program!,
          frameImage: frameImage!,
          lutImage: lutImage!,
          grade: grade,
        ),
      );
    } else if (frameImage != null) {
      content = RawImage(image: frameImage, fit: BoxFit.cover);
    } else {
      content = Container(
        color: StudioTheme.panelSurface,
        child: const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: StudioTheme.crimsonRed,
            ),
          ),
        ),
      );
    }

    if (hasAiCutout) {
      content = Stack(
        fit: StackFit.expand,
        children: [
          Opacity(opacity: 0.25, child: content),
          ClipOval(child: content),
        ],
      );
    }

    if (maskEnabled) {
      content = Stack(
        fit: StackFit.expand,
        children: [
          content,
          IgnorePointer(
            child: CustomPaint(
              painter: _PenMaskOverlayPainter(feather: maskFeather),
            ),
          ),
        ],
      );
    }

    return content;
  }
}

class _CinemaShaderPainter extends CustomPainter {
  _CinemaShaderPainter({
    required this.program,
    required this.frameImage,
    required this.lutImage,
    required this.grade,
  });

  final ui.FragmentProgram program;
  final ui.Image frameImage;
  final ui.Image lutImage;
  final ColorGradeModel grade;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final shader = program.fragmentShader();

    final sh = grade.shadows.toRgbOffset(strength: 0.28);
    final md = grade.midtones.toRgbOffset(strength: 0.28);
    final hi = grade.highlights.toRgbOffset(strength: 0.28);

    // Uniform indices match declarations in shaders/cinema_grade.frag
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, grade.exposure);
    shader.setFloat(3, grade.contrast);
    shader.setFloat(4, grade.saturation);
    shader.setFloat(5, grade.lutPreset == LutPreset.none ? 0.0 : grade.lutIntensity);
    shader.setFloat(6, grade.vignette);
    shader.setFloat(7, grade.hueShift);
    shader.setFloat(8, grade.selectiveSaturation);

    shader.setFloat(9, sh[0]);
    shader.setFloat(10, sh[1]);
    shader.setFloat(11, sh[2]);

    shader.setFloat(12, md[0]);
    shader.setFloat(13, md[1]);
    shader.setFloat(14, md[2]);

    shader.setFloat(15, hi[0]);
    shader.setFloat(16, hi[1]);
    shader.setFloat(17, hi[2]);

    shader.setImageSampler(0, frameImage);
    shader.setImageSampler(1, lutImage);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _CinemaShaderPainter oldDelegate) {
    return oldDelegate.frameImage != frameImage ||
        oldDelegate.lutImage != lutImage ||
        oldDelegate.grade != grade;
  }
}

class _OverlayLayerWidget extends StatelessWidget {
  const _OverlayLayerWidget({
    required this.clip,
    required this.playheadSeconds,
  });

  final ClipModel clip;
  final double playheadSeconds;

  @override
  Widget build(BuildContext context) {
    final localTime =
        (playheadSeconds - clip.startTimeSeconds).clamp(0.0, clip.durationSeconds);
    final posX = KeyframeModel.evaluate(
        clip.keyframes, KeyframeProperty.positionX, localTime);
    final posY = KeyframeModel.evaluate(
        clip.keyframes, KeyframeProperty.positionY, localTime);
    final scale =
        KeyframeModel.evaluate(clip.keyframes, KeyframeProperty.scale, localTime);
    final opacity = KeyframeModel.evaluate(
        clip.keyframes, KeyframeProperty.opacity, localTime);

    final blend = switch (clip.blendMode) {
      BlendModeType.normal => BlendMode.srcOver,
      BlendModeType.screen => BlendMode.screen,
      BlendModeType.multiply => BlendMode.multiply,
      BlendModeType.overlay => BlendMode.overlay,
      BlendModeType.add => BlendMode.plus,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        return IgnorePointer(
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(
                posX * constraints.maxWidth,
                posY * constraints.maxHeight,
              ),
              child: Transform.scale(
                scale: scale.clamp(0.15, 3.0),
                child: Center(
                  child: clip.type == ClipType.text
                      ? ShaderMask(
                          blendMode: blend,
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [Colors.white, Color(0xFFFFD166)],
                          ).createShader(bounds),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                                width: 1,
                              ),
                              color: Colors.black.withValues(alpha: 0.28),
                            ),
                            child: Text(
                              clip.overlayText.isEmpty
                                  ? clip.name
                                  : clip.overlayText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 3.2,
                              ),
                            ),
                          ),
                        )
                      : Container(
                          width: constraints.maxWidth * 0.86,
                          height: constraints.maxHeight * 0.86,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: StudioTheme.amberGold,
                              width: 2,
                            ),
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFFE08D52),
                                Color(0xFF42222C),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.65),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Container(
                              margin: const EdgeInsets.all(6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'PIP • ${clip.blendMode.label}',
                                style: const TextStyle(
                                  fontSize: 9,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PenMaskOverlayPainter extends CustomPainter {
  _PenMaskOverlayPainter({required this.feather});
  final double feather;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.5),
      width: size.width * 0.62,
      height: size.height * 0.68,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(28));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = StudioTheme.amberGold.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    // Feather boundary hint
    canvas.drawRRect(
      rrect.inflate(feather * 16),
      Paint()
        ..color = StudioTheme.amberGold.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    // Bezier corner handles
    for (final pt in [
      rect.topCenter,
      rect.bottomCenter,
      rect.centerLeft,
      rect.centerRight,
    ]) {
      canvas.drawRect(
        Rect.fromCenter(center: pt, width: 6, height: 6),
        Paint()..color = StudioTheme.amberGold,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PenMaskOverlayPainter oldDelegate) =>
      oldDelegate.feather != feather;
}

class _MotionTrackReticlePainter extends CustomPainter {
  _MotionTrackReticlePainter({required this.time});
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * (0.5 + 0.08 * math.sin(time * 1.8));
    final cy = size.height * (0.48 + 0.05 * math.cos(time * 1.3));
    final center = Offset(cx, cy);
    final paint = Paint()
      ..color = StudioTheme.tealWaveform
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRect(Rect.fromCenter(center: center, width: 38, height: 38), paint);
    canvas.drawCircle(center, 4, paint);
  }

  @override
  bool shouldRepaint(covariant _MotionTrackReticlePainter oldDelegate) =>
      oldDelegate.time != time;
}
