import 'package:cinema_studio/core/engine/editor_controller.dart';
import 'package:cinema_studio/core/engine/ffmpeg_export_pipeline.dart';
import 'package:cinema_studio/core/engine/hald_lut_generator.dart';
import 'package:cinema_studio/core/utils/timecode_formatter.dart';
import 'package:cinema_studio/data/models/color_grade_model.dart';
import 'package:cinema_studio/data/models/keyframe_model.dart';
import 'package:cinema_studio/data/models/project_model.dart';
import 'package:cinema_studio/data/models/track_model.dart';
import 'package:cinema_studio/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TimecodeFormatter', () {
    test('formats SMPTE HH:MM:SS:FF accurately at 24fps and 60fps', () {
      expect(TimecodeFormatter.format(0.0, fps: 24), '00:00:00:00');
      expect(TimecodeFormatter.format(65.5, fps: 24), '00:01:05:12');
      expect(TimecodeFormatter.format(1.5, fps: 60), '00:00:01:30');
    });
  });

  group('EditorController Undo/Redo & Timeline Mutations', () {
    test('splitAtPlayhead splits clip and supports Undo/Redo', () {
      final ctrl = EditorController();
      final initialV1Count =
          ctrl.state.project.getTrack(TrackKind.mainVideo)!.clips.length;

      ctrl.selectClip('clip_v1_01');
      ctrl.seek(2.0);
      ctrl.splitAtPlayhead();

      expect(
        ctrl.state.project.getTrack(TrackKind.mainVideo)!.clips.length,
        initialV1Count + 1,
      );
      expect(ctrl.state.canUndo, isTrue);

      ctrl.undo();
      expect(
        ctrl.state.project.getTrack(TrackKind.mainVideo)!.clips.length,
        initialV1Count,
      );
      expect(ctrl.state.canRedo, isTrue);

      ctrl.redo();
      expect(
        ctrl.state.project.getTrack(TrackKind.mainVideo)!.clips.length,
        initialV1Count + 1,
      );
    });

    test('rippleDeleteSelectedClip removes clip and closes timeline gap', () {
      final ctrl = EditorController();
      final secondClipStartBefore =
          ctrl.state.project.findClipById('clip_v1_02')!.startTimeSeconds;
      final firstClipDur =
          ctrl.state.project.findClipById('clip_v1_01')!.durationSeconds;

      ctrl.selectClip('clip_v1_01');
      ctrl.rippleDeleteSelectedClip();

      expect(ctrl.state.project.findClipById('clip_v1_01'), isNull);
      final secondAfter = ctrl.state.project.findClipById('clip_v1_02')!;
      expect(
        secondAfter.startTimeSeconds,
        closeTo(secondClipStartBefore - firstClipDur, 0.001),
      );
    });

    test('trimClipRight respects media bounds and records single undo step', () {
      final ctrl = EditorController();
      final beforeDur =
          ctrl.state.project.findClipById('clip_v1_01')!.durationSeconds;

      ctrl.beginDragSession();
      ctrl.trimClipRight('clip_v1_01', -1.0);
      ctrl.commitDragSession('Trim Clip');

      final afterDur =
          ctrl.state.project.findClipById('clip_v1_01')!.durationSeconds;
      expect(afterDur, closeTo(beforeDur - 1.0, 0.001));
      expect(ctrl.state.undoStack.last.label, 'Trim Clip');

      ctrl.undo();
      expect(
        ctrl.state.project.findClipById('clip_v1_01')!.durationSeconds,
        closeTo(beforeDur, 0.001),
      );
    });
  });

  group('Keyframe & Color Grade Serialization', () {
    test('evaluates smoothstep interpolated keyframes', () {
      const kfs = [
        KeyframeModel(
          id: 'k1',
          property: KeyframeProperty.opacity,
          timeOffsetSeconds: 0.0,
          value: 0.0,
        ),
        KeyframeModel(
          id: 'k2',
          property: KeyframeProperty.opacity,
          timeOffsetSeconds: 2.0,
          value: 1.0,
        ),
      ];
      expect(KeyframeModel.evaluate(kfs, KeyframeProperty.opacity, 0.0), 0.0);
      expect(KeyframeModel.evaluate(kfs, KeyframeProperty.opacity, 1.0), 0.5);
      expect(KeyframeModel.evaluate(kfs, KeyframeProperty.opacity, 2.0), 1.0);
    });

    test('ProjectModel JSON round-trip preserves color wheels and LUTs', () {
      final ctrl = EditorController();
      ctrl.updateActiveColorGrade(
        (g) => g.copyWith(
          lutPreset: LutPreset.kodak2383,
          exposure: 0.65,
          shadows: const ColorWheelValue(dx: 0.3, dy: -0.2, lift: 0.05),
        ),
        commitImmediately: true,
      );

      final jsonStr = ctrl.state.project.toJsonString();
      final restored = ProjectModel.fromJsonString(jsonStr);
      final clip = restored.findClipById('clip_v1_01')!;
      expect(clip.colorGrade.lutPreset, LutPreset.kodak2383);
      expect(clip.colorGrade.exposure, closeTo(0.65, 0.0001));
      expect(clip.colorGrade.shadows.dx, closeTo(0.3, 0.0001));
    });
  });

  group('FFmpegExportPipeline & Hald LUTs', () {
    test('generates filter_complex with trim, setpts, eq, lut3d, and concat', () {
      final ctrl = EditorController();
      final plan = FFmpegExportPipeline.buildPlan(ctrl.state.project);

      expect(plan.filterComplex, contains('trim='));
      expect(plan.filterComplex, contains('setpts='));
      expect(plan.filterComplex, contains('eq='));
      expect(plan.filterComplex, contains('lut3d='));
      expect(plan.filterComplex, contains('concat=n=3:v=1:a=0'));
      expect(plan.cubeFiles.keys, contains('teal_orange.cube'));
    });

    test('builds valid 17x17x17 .cube content', () {
      final cube = HaldLutGenerator.buildCubeContent(LutPreset.bleachBypass);
      expect(cube, contains('LUT_3D_SIZE 17'));
      expect(cube, contains('TITLE "Bleach Bypass"'));
    });
  });

  group('MasterEditorScreen Widget Smoke Test', () {
    testWidgets('switches between CUT, COLOR, and PRO / VFX modes',
        (tester) async {
      await tester.pumpWidget(const ProviderScope(child: CinemaStudioApp()));
      await tester.pump();

      expect(find.text('Split'), findsOneWidget);
      expect(find.text('Ripple Delete'), findsOneWidget);

      // Switch to COLOR mode -> reveals 3-way color wheels & waveform scope toggle
      await tester.tap(find.text('COLOR'));
      await tester.pumpAndSettle();

      expect(find.text('SHADOWS'), findsOneWidget);
      expect(find.text('MIDTONES'), findsOneWidget);
      expect(find.text('HIGHLIGHTS'), findsOneWidget);
      expect(find.byTooltip('Toggle Waveform Scope'), findsOneWidget);

      // Switch to PRO / VFX mode -> reveals Keyframe, Speed Graph, Pen Mask
      await tester.tap(find.text('PRO / VFX'));
      await tester.pumpAndSettle();

      expect(find.text('Keyframe'), findsOneWidget);
      expect(find.text('Speed Graph'), findsOneWidget);
      expect(find.text('Voice De-Noise'), findsOneWidget);
    });
  });
}
