import 'dart:math' as math;

import 'clip_model.dart';
import 'color_grade_model.dart';
import 'keyframe_model.dart';
import 'project_model.dart';
import 'track_model.dart';

/// Builds a rich pre-loaded cinema project so every slider, color wheel,
/// timeline trim handle, keyframe, and mode works immediately on launch.
class SampleProjectFactory {
  SampleProjectFactory._();

  static List<double> generateWaveformPeaks(int count, {int seed = 7}) {
    final rng = math.Random(seed);
    return List<double>.generate(count, (i) {
      final beat = (i % 8 == 0) ? 0.35 : 0.0;
      final envelope = 0.25 + 0.55 * (0.5 + 0.5 * math.sin(i * 0.42));
      return (envelope + beat + rng.nextDouble() * 0.22).clamp(0.08, 1.0);
    });
  }

  static ProjectModel createDefaultProject() {
    return ProjectModel(
      id: 'proj_cinema_01',
      title: 'Tokyo_Nocturne_Cut04',
      resolutionPreset: ResolutionPreset.res4k60,
      aspectRatio: AspectRatioMode.landscape16x9,
      tracks: [
        TrackModel(
          id: 'track_v2',
          label: 'V2',
          kind: TrackKind.overlay,
          clips: [
            ClipModel(
              id: 'clip_v2_title',
              name: 'Title: NEON DRIFT',
              type: ClipType.text,
              startTimeSeconds: 0.6,
              durationSeconds: 3.4,
              sourceDurationSeconds: 8.0,
              sampleStyle: SampleSceneStyle.cyberTitle,
              overlayText: 'NEON DRIFT // 04',
              blendMode: BlendModeType.screen,
              keyframes: const [
                KeyframeModel(
                  id: 'kf_title_1',
                  property: KeyframeProperty.opacity,
                  timeOffsetSeconds: 0.0,
                  value: 0.0,
                ),
                KeyframeModel(
                  id: 'kf_title_2',
                  property: KeyframeProperty.opacity,
                  timeOffsetSeconds: 0.7,
                  value: 1.0,
                ),
                KeyframeModel(
                  id: 'kf_title_3',
                  property: KeyframeProperty.scale,
                  timeOffsetSeconds: 0.0,
                  value: 0.88,
                ),
                KeyframeModel(
                  id: 'kf_title_4',
                  property: KeyframeProperty.scale,
                  timeOffsetSeconds: 2.8,
                  value: 1.08,
                ),
              ],
            ),
            ClipModel(
              id: 'clip_v2_pip',
              name: 'PIP_B_Cam_02',
              type: ClipType.overlay,
              startTimeSeconds: 5.2,
              durationSeconds: 4.1,
              sourceDurationSeconds: 10.0,
              sampleStyle: SampleSceneStyle.goldenPortrait,
              blendMode: BlendModeType.normal,
              maskEnabled: true,
              keyframes: const [
                KeyframeModel(
                  id: 'kf_pip_1',
                  property: KeyframeProperty.positionX,
                  timeOffsetSeconds: 0.0,
                  value: 0.24,
                ),
                KeyframeModel(
                  id: 'kf_pip_2',
                  property: KeyframeProperty.positionY,
                  timeOffsetSeconds: 0.0,
                  value: -0.18,
                ),
                KeyframeModel(
                  id: 'kf_pip_3',
                  property: KeyframeProperty.scale,
                  timeOffsetSeconds: 0.0,
                  value: 0.36,
                ),
              ],
            ),
          ],
        ),
        TrackModel(
          id: 'track_v1',
          label: 'V1',
          kind: TrackKind.mainVideo,
          clips: [
            ClipModel(
              id: 'clip_v1_01',
              name: 'A001_Shibuya_Rain.mov',
              type: ClipType.video,
              startTimeSeconds: 0.0,
              durationSeconds: 4.5,
              sourceStartSeconds: 0.5,
              sourceDurationSeconds: 14.0,
              sampleStyle: SampleSceneStyle.neonStreet,
              captionText: 'Midnight neon reflections on wet asphalt',
              hasAutoCaptions: true,
              colorGrade: const ColorGradeModel(
                lutPreset: LutPreset.tealOrange,
                lutIntensity: 0.65,
                contrast: 1.08,
                saturation: 1.12,
              ),
              keyframes: const [
                KeyframeModel(
                  id: 'kf_v1_s1',
                  property: KeyframeProperty.scale,
                  timeOffsetSeconds: 0.0,
                  value: 1.0,
                ),
                KeyframeModel(
                  id: 'kf_v1_s2',
                  property: KeyframeProperty.scale,
                  timeOffsetSeconds: 4.0,
                  value: 1.08,
                ),
              ],
            ),
            ClipModel(
              id: 'clip_v1_02',
              name: 'A002_Golden_Portrait.mov',
              type: ClipType.video,
              startTimeSeconds: 4.5,
              durationSeconds: 4.2,
              sourceStartSeconds: 1.0,
              sourceDurationSeconds: 12.0,
              sampleStyle: SampleSceneStyle.goldenPortrait,
              transitionIn: TransitionType.crossDissolve,
              colorGrade: const ColorGradeModel(
                lutPreset: LutPreset.kodak2383,
                lutIntensity: 0.55,
                exposure: 0.15,
                contrast: 1.05,
                saturation: 1.05,
              ),
            ),
            ClipModel(
              id: 'clip_v1_03',
              name: 'A003_Alpine_Ridge_4K.mov',
              type: ClipType.video,
              startTimeSeconds: 8.7,
              durationSeconds: 4.8,
              sourceStartSeconds: 0.0,
              sourceDurationSeconds: 15.0,
              sampleStyle: SampleSceneStyle.alpineDrone,
              transitionIn: TransitionType.whipPan,
              speed: 1.25,
              speedCurvePoints: const [1.0, 1.5, 1.25, 0.9],
              colorGrade: const ColorGradeModel(
                lutPreset: LutPreset.moodyDark,
                lutIntensity: 0.50,
                contrast: 1.12,
              ),
            ),
          ],
        ),
        TrackModel(
          id: 'track_a1',
          label: 'A1',
          kind: TrackKind.audio,
          clips: [
            ClipModel(
              id: 'clip_a1_bgm',
              name: 'Anamorphic_Score_124BPM.wav',
              type: ClipType.audio,
              startTimeSeconds: 0.0,
              durationSeconds: 13.5,
              sourceDurationSeconds: 32.0,
              sampleStyle: SampleSceneStyle.synthPulse,
              volume: 0.85,
              audioEqPreset: 'Warm Cinema',
              voiceDenoiseAmount: 0.3,
              waveformPeaks: generateWaveformPeaks(160, seed: 42),
            ),
          ],
        ),
      ],
    );
  }
}
