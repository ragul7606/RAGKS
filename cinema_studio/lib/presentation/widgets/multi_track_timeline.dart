import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/editor_controller.dart';
import '../../core/theme/studio_theme.dart';
import '../../core/utils/timecode_formatter.dart';
import '../../data/models/clip_model.dart';
import '../../data/models/color_grade_model.dart';
import '../../data/models/track_model.dart';

/// Multi-track studio timeline with a fixed center crimson playhead,
/// pinch-to-zoom time scaling (`pixelsPerSecond`), custom-painted waveforms,
/// keyframe diamonds, draggable Amber Gold trim handles, and a collapsed
/// single-row mini filmstrip in COLOR mode.
class MultiTrackTimeline extends ConsumerStatefulWidget {
  const MultiTrackTimeline({super.key});

  @override
  ConsumerState<MultiTrackTimeline> createState() => _MultiTrackTimelineState();
}

class _MultiTrackTimelineState extends ConsumerState<MultiTrackTimeline> {
  final ScrollController _scrollController = ScrollController();
  bool _isSyncingFromState = false;
  double _zoomStartPps = 64.0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _syncScrollToPlayhead(double playheadSeconds, double pps) {
    if (!_scrollController.hasClients) return;
    final targetOffset = (playheadSeconds * pps)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    if ((_scrollController.offset - targetOffset).abs() > 0.8) {
      _isSyncingFromState = true;
      _scrollController.jumpTo(targetOffset);
      _isSyncingFromState = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorControllerProvider);
    final controller = ref.read(editorControllerProvider.notifier);

    ref.listen<EditorState>(editorControllerProvider, (prev, next) {
      if (prev == null ||
          prev.playheadSeconds != next.playheadSeconds ||
          prev.pixelsPerSecond != next.pixelsPerSecond ||
          prev.mode != next.mode) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _syncScrollToPlayhead(next.playheadSeconds, next.pixelsPerSecond);
          }
        });
      }
    });

    final isColorCollapsed = state.mode == EditorMode.color;
    final pps = state.pixelsPerSecond;
    final totalDur = math.max(state.project.totalDurationSeconds + 4.0, 16.0);

    return Container(
      color: StudioTheme.scaffoldBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const trackLabelWidth = 38.0;
          final timelineViewportWidth =
              math.max(100.0, constraints.maxWidth - trackLabelWidth);
          final halfViewport = timelineViewportWidth / 2.0;
          final contentWidth = totalDur * pps + timelineViewportWidth;

          return Row(
            children: [
              // Sticky left track header column
              Container(
                width: trackLabelWidth,
                decoration: const BoxDecoration(
                  color: StudioTheme.panelSurface,
                  border: Border(
                    right: BorderSide(color: StudioTheme.panelBorder, width: 1),
                  ),
                ),
                child: Column(
                  children: [
                    // Ruler corner with quick zoom buttons for web/desktop precision
                    Container(
                      height: 24,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                              color: StudioTheme.panelBorder, width: 0.7),
                        ),
                      ),
                      child: InkWell(
                        onTap: () {
                          final next = pps > 110 ? 48.0 : pps + 24.0;
                          controller.setPixelsPerSecond(next);
                        },
                        child: Text(
                          '${(pps / 64.0).toStringAsFixed(1)}x',
                          style: StudioTheme.tabularMono.copyWith(
                            fontSize: 9,
                            color: StudioTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    if (isColorCollapsed)
                      Expanded(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: StudioTheme.panelElevated,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'V1',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: StudioTheme.amberGold,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: state.project.tracks.map((track) {
                            return _TrackLabelCell(
                              track: track,
                              onTapMute: () =>
                                  controller.toggleTrackMute(track.id),
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                ),
              ),

              // Scrollable timeline canvas with fixed center crimson playhead
              Expanded(
                child: Listener(
                  onPointerSignal: (signal) {
                    if (signal is PointerScrollEvent &&
                        signal.scrollDelta.dy != 0) {
                      // Horizontal wheel or zoom shortcut
                      if (signal.scrollDelta.dx.abs() < 0.1) {
                        final delta = -signal.scrollDelta.dy * 0.15;
                        controller.setPixelsPerSecond(pps + delta);
                      }
                    }
                  },
                  child: GestureDetector(
                    onScaleStart: (details) {
                      _zoomStartPps = pps;
                    },
                    onScaleUpdate: (details) {
                      if (details.pointerCount >= 2 ||
                          (details.scale - 1.0).abs() > 0.04) {
                        controller.setPixelsPerSecond(
                          _zoomStartPps * details.scale,
                        );
                      }
                    },
                    child: Stack(
                      children: [
                        NotificationListener<ScrollNotification>(
                          onNotification: (notification) {
                            if (_isSyncingFromState) return false;
                            if (notification is ScrollUpdateNotification &&
                                _scrollController.hasClients) {
                              final nextTime = (_scrollController.offset / pps)
                                  .clamp(0.0, state.project.totalDurationSeconds);
                              if ((nextTime - state.playheadSeconds).abs() >
                                  0.005) {
                                controller.seek(nextTime);
                              }
                            }
                            return false;
                          },
                          child: ScrollConfiguration(
                            behavior:
                                ScrollConfiguration.of(context).copyWith(
                              dragDevices: {
                                PointerDeviceKind.touch,
                                PointerDeviceKind.mouse,
                                PointerDeviceKind.trackpad,
                              },
                            ),
                            child: SingleChildScrollView(
                              controller: _scrollController,
                              scrollDirection: Axis.horizontal,
                              physics: const ClampingScrollPhysics(),
                              child: SizedBox(
                                width: contentWidth,
                                height: constraints.maxHeight,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Time Ruler
                                    SizedBox(
                                      height: 24,
                                      width: contentWidth,
                                      child: CustomPaint(
                                        painter: _TimeRulerPainter(
                                          pixelsPerSecond: pps,
                                          leadingOffset: halfViewport,
                                          totalSeconds: totalDur,
                                        ),
                                      ),
                                    ),
                                    // Track Lanes
                                    Expanded(
                                      child: isColorCollapsed
                                          ? _CollapsedFilmstripRow(
                                              track: state.project
                                                  .getTrack(TrackKind.mainVideo),
                                              selectedClipId:
                                                  state.selectedClipId,
                                              pixelsPerSecond: pps,
                                              leadingOffset: halfViewport,
                                              onSelectClip:
                                                  controller.selectClip,
                                            )
                                          : Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceEvenly,
                                              children: state.project.tracks
                                                  .map((track) {
                                                return _TimelineTrackLane(
                                                  track: track,
                                                  selectedClipId:
                                                      state.selectedClipId,
                                                  pixelsPerSecond: pps,
                                                  leadingOffset: halfViewport,
                                                  showKeyframes: state.mode ==
                                                      EditorMode.proVfx,
                                                  onSelectClip:
                                                      controller.selectClip,
                                                  onTrimStart:
                                                      controller.beginDragSession,
                                                  onTrimLeft:
                                                      controller.trimClipLeft,
                                                  onTrimRight:
                                                      controller.trimClipRight,
                                                  onTrimEnd: () => controller
                                                      .commitDragSession(
                                                          'Trim Clip'),
                                                );
                                              }).toList(),
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Fixed Center Crimson Playhead
                        Positioned(
                          left: halfViewport - 0.8,
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Column(
                              children: [
                                // Playhead cap
                                Container(
                                  width: 11,
                                  height: 11,
                                  decoration: const BoxDecoration(
                                    color: StudioTheme.crimsonRed,
                                    borderRadius: BorderRadius.only(
                                      bottomLeft: Radius.circular(3),
                                      bottomRight: Radius.circular(3),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    width: 1.8,
                                    color: StudioTheme.crimsonRed,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TrackLabelCell extends StatelessWidget {
  const _TrackLabelCell({
    required this.track,
    required this.onTapMute,
  });

  final TrackModel track;
  final VoidCallback onTapMute;

  @override
  Widget build(BuildContext context) {
    final badgeColor = switch (track.kind) {
      TrackKind.overlay => const Color(0xFFAB7DFF),
      TrackKind.mainVideo => StudioTheme.amberGold,
      TrackKind.audio => StudioTheme.tealWaveform,
    };

    return InkWell(
      onTap: onTapMute,
      child: SizedBox(
        height: track.kind == TrackKind.mainVideo ? 50 : 38,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              track.label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: track.isMuted ? StudioTheme.textMuted : badgeColor,
              ),
            ),
            const SizedBox(height: 2),
            Icon(
              track.isMuted
                  ? (track.kind == TrackKind.audio
                      ? Icons.volume_off_rounded
                      : Icons.visibility_off_rounded)
                  : (track.kind == TrackKind.audio
                      ? Icons.graphic_eq_rounded
                      : Icons.visibility_rounded),
              size: 11,
              color: track.isMuted
                  ? StudioTheme.crimsonRed
                  : StudioTheme.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _CollapsedFilmstripRow extends StatelessWidget {
  const _CollapsedFilmstripRow({
    required this.track,
    required this.selectedClipId,
    required this.pixelsPerSecond,
    required this.leadingOffset,
    required this.onSelectClip,
  });

  final TrackModel? track;
  final String? selectedClipId;
  final double pixelsPerSecond;
  final double leadingOffset;
  final ValueChanged<String> onSelectClip;

  @override
  Widget build(BuildContext context) {
    final clips = track?.clips ?? const [];
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: const BoxDecoration(
        color: StudioTheme.trackBg,
        border: Border.symmetric(
          horizontal: BorderSide(color: StudioTheme.panelBorder, width: 0.6),
        ),
      ),
      child: Stack(
        children: clips.map((clip) {
          final left = leadingOffset + clip.startTimeSeconds * pixelsPerSecond;
          final width = math.max(24.0, clip.durationSeconds * pixelsPerSecond);
          final isSelected = clip.id == selectedClipId;
          return Positioned(
            left: left,
            top: 4,
            bottom: 4,
            width: width,
            child: GestureDetector(
              onTap: () => onSelectClip(clip.id),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: StudioTheme.videoClipFill,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: isSelected
                        ? StudioTheme.amberGold
                        : StudioTheme.panelBorder,
                    width: isSelected ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        clip.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: StudioTheme.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (clip.colorGrade.lutPreset != LutPreset.none) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: StudioTheme.crimsonRed.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          clip.colorGrade.lutPreset.label,
                          style: const TextStyle(
                            fontSize: 8.5,
                            color: StudioTheme.amberGold,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _TimelineTrackLane extends StatelessWidget {
  const _TimelineTrackLane({
    required this.track,
    required this.selectedClipId,
    required this.pixelsPerSecond,
    required this.leadingOffset,
    required this.showKeyframes,
    required this.onSelectClip,
    required this.onTrimStart,
    required this.onTrimLeft,
    required this.onTrimRight,
    required this.onTrimEnd,
  });

  final TrackModel track;
  final String? selectedClipId;
  final double pixelsPerSecond;
  final double leadingOffset;
  final bool showKeyframes;
  final ValueChanged<String> onSelectClip;
  final VoidCallback onTrimStart;
  final void Function(String clipId, double deltaSeconds) onTrimLeft;
  final void Function(String clipId, double deltaSeconds) onTrimRight;
  final VoidCallback onTrimEnd;

  @override
  Widget build(BuildContext context) {
    final laneHeight = switch (track.kind) {
      TrackKind.overlay => 36.0,
      TrackKind.mainVideo => 52.0,
      TrackKind.audio => 42.0,
    };

    return Container(
      height: laneHeight,
      decoration: BoxDecoration(
        color: StudioTheme.trackBg.withValues(alpha: track.isMuted ? 0.45 : 1.0),
        border: const Border(
          bottom: BorderSide(color: StudioTheme.panelBorder, width: 0.5),
        ),
      ),
      child: Stack(
        children: track.clips.map((clip) {
          final left = leadingOffset + clip.startTimeSeconds * pixelsPerSecond;
          final width = math.max(24.0, clip.durationSeconds * pixelsPerSecond);
          final isSelected = clip.id == selectedClipId;

          return Positioned(
            left: left,
            top: 3,
            bottom: 3,
            width: width,
            child: _TimelineClipTile(
              clip: clip,
              trackKind: track.kind,
              isSelected: isSelected,
              showKeyframes: showKeyframes,
              pixelsPerSecond: pixelsPerSecond,
              onTap: () => onSelectClip(clip.id),
              onTrimStart: onTrimStart,
              onTrimLeft: (deltaPx) =>
                  onTrimLeft(clip.id, deltaPx / pixelsPerSecond),
              onTrimRight: (deltaPx) =>
                  onTrimRight(clip.id, deltaPx / pixelsPerSecond),
              onTrimEnd: onTrimEnd,
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _TimelineClipTile extends StatelessWidget {
  const _TimelineClipTile({
    required this.clip,
    required this.trackKind,
    required this.isSelected,
    required this.showKeyframes,
    required this.pixelsPerSecond,
    required this.onTap,
    required this.onTrimStart,
    required this.onTrimLeft,
    required this.onTrimRight,
    required this.onTrimEnd,
  });

  final ClipModel clip;
  final TrackKind trackKind;
  final bool isSelected;
  final bool showKeyframes;
  final double pixelsPerSecond;
  final VoidCallback onTap;
  final VoidCallback onTrimStart;
  final ValueChanged<double> onTrimLeft;
  final ValueChanged<double> onTrimRight;
  final VoidCallback onTrimEnd;

  @override
  Widget build(BuildContext context) {
    final fillColor = switch (trackKind) {
      TrackKind.overlay => StudioTheme.overlayClipFill,
      TrackKind.mainVideo => StudioTheme.videoClipFill,
      TrackKind.audio => StudioTheme.audioClipFill,
    };

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Clip Body
          Container(
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: isSelected
                    ? StudioTheme.amberGold
                    : StudioTheme.panelBorder,
                width: isSelected ? 2.0 : 1.0,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (trackKind == TrackKind.audio)
                    CustomPaint(
                      painter: _AudioWaveformPainter(
                        peaks: clip.waveformPeaks,
                        color: StudioTheme.tealWaveform,
                      ),
                    )
                  else if (trackKind == TrackKind.mainVideo)
                    CustomPaint(
                      painter: _VideoFilmstripPainter(style: clip.sampleStyle),
                    ),

                  // Clip Label & Badges
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 3),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            clip.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: StudioTheme.textPrimary,
                              shadows: [
                                Shadow(color: Colors.black87, blurRadius: 3),
                              ],
                            ),
                          ),
                        ),
                        if ((clip.speed - 1.0).abs() > 0.05) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 3, vertical: 1),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              '${clip.speed.toStringAsFixed(1)}x',
                              style: StudioTheme.tabularMono.copyWith(
                                fontSize: 8.5,
                                color: StudioTheme.amberGold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Keyframe Diamond Markers
                  if (clip.keyframes.isNotEmpty)
                    for (final kf in clip.keyframes)
                      Positioned(
                        left: (kf.timeOffsetSeconds * pixelsPerSecond)
                            .clamp(4.0, math.max(4.0, clip.durationSeconds * pixelsPerSecond - 10)),
                        bottom: 3,
                        child: Transform.rotate(
                          angle: math.pi / 4,
                          child: Container(
                            width: showKeyframes ? 7.5 : 5.5,
                            height: showKeyframes ? 7.5 : 5.5,
                            decoration: BoxDecoration(
                              color: showKeyframes
                                  ? StudioTheme.amberGold
                                  : Colors.white.withValues(alpha: 0.75),
                              border: Border.all(
                                color: Colors.black,
                                width: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),

          // Left & Right Draggable Amber Gold Trim Handles when clip is tapped
          if (isSelected) ...[
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 14,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => onTrimStart(),
                onHorizontalDragUpdate: (d) => onTrimLeft(d.delta.dx),
                onHorizontalDragEnd: (_) => onTrimEnd(),
                child: Container(
                  decoration: const BoxDecoration(
                    color: StudioTheme.amberGold,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(4),
                      bottomLeft: Radius.circular(4),
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.chevron_left_rounded,
                      size: 13,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 14,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => onTrimStart(),
                onHorizontalDragUpdate: (d) => onTrimRight(d.delta.dx),
                onHorizontalDragEnd: (_) => onTrimEnd(),
                child: Container(
                  decoration: const BoxDecoration(
                    color: StudioTheme.amberGold,
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(4),
                      bottomRight: Radius.circular(4),
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 13,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimeRulerPainter extends CustomPainter {
  _TimeRulerPainter({
    required this.pixelsPerSecond,
    required this.leadingOffset,
    required this.totalSeconds,
  });

  final double pixelsPerSecond;
  final double leadingOffset;
  final double totalSeconds;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = StudioTheme.panelSurface;
    canvas.drawRect(Offset.zero & size, bgPaint);

    final borderPaint = Paint()
      ..color = StudioTheme.panelBorder
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      borderPaint,
    );

    final tickPaint = Paint()
      ..color = StudioTheme.textMuted
      ..strokeWidth = 1.0;

    final stepSeconds = pixelsPerSecond >= 110
        ? 0.5
        : pixelsPerSecond >= 50
            ? 1.0
            : 2.0;

    for (var t = 0.0; t <= totalSeconds; t += stepSeconds) {
      final x = leadingOffset + t * pixelsPerSecond;
      final isMajor = (t % (stepSeconds * 2)).abs() < 0.01;
      final tickH = isMajor ? 9.0 : 5.0;
      canvas.drawLine(
        Offset(x, size.height - tickH),
        Offset(x, size.height),
        tickPaint,
      );

      if (isMajor) {
        final tp = TextPainter(
          text: TextSpan(
            text: TimecodeFormatter.formatRulerTick(t),
            style: StudioTheme.tabularMono.copyWith(
              fontSize: 9,
              color: StudioTheme.textSecondary,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x + 3, 3));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TimeRulerPainter oldDelegate) {
    return oldDelegate.pixelsPerSecond != pixelsPerSecond ||
        oldDelegate.leadingOffset != leadingOffset ||
        oldDelegate.totalSeconds != totalSeconds;
  }
}

class _AudioWaveformPainter extends CustomPainter {
  _AudioWaveformPainter({
    required this.peaks,
    required this.color,
  });

  final List<double> peaks;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final data = peaks.isEmpty
        ? const [0.3, 0.7, 0.5, 0.9, 0.4, 0.8, 0.6, 0.45]
        : peaks;

    final paint = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.0;

    final midY = size.height * 0.54;
    const stride = 4.0;
    final barCount = math.max(1, (size.width / stride).floor());

    for (var i = 0; i < barCount; i++) {
      final sampleIdx = ((i / barCount) * data.length).floor() % data.length;
      final amp = data[sampleIdx].clamp(0.1, 1.0);
      final halfH = amp * (size.height * 0.36);
      final x = i * stride + 2.0;
      canvas.drawLine(
        Offset(x, midY - halfH),
        Offset(x, midY + halfH),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AudioWaveformPainter oldDelegate) =>
      oldDelegate.peaks != peaks || oldDelegate.color != color;
}

class _VideoFilmstripPainter extends CustomPainter {
  _VideoFilmstripPainter({required this.style});
  final SampleSceneStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = switch (style) {
      SampleSceneStyle.neonStreet => const [
          Color(0xFF13263E),
          Color(0xFF281933),
          Color(0xFF142A3A),
        ],
      SampleSceneStyle.goldenPortrait => const [
          Color(0xFF5D3528),
          Color(0xFF8B4F30),
          Color(0xFF3E2220),
        ],
      SampleSceneStyle.alpineDrone => const [
          Color(0xFF22374D),
          Color(0xFF355570),
          Color(0xFF1D2938),
        ],
      _ => const [Color(0xFF232531), Color(0xFF2F3242)],
    };

    final paint = Paint()
      ..shader = LinearGradient(colors: colors).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, paint);

    // Subtle filmstrip frame dividers
    final divPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..strokeWidth = 1.0;
    for (var x = 44.0; x < size.width; x += 44.0) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), divPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VideoFilmstripPainter oldDelegate) =>
      oldDelegate.style != style;
}
