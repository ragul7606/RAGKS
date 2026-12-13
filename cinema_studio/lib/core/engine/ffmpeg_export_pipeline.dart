import '../../data/models/clip_model.dart';
import '../../data/models/color_grade_model.dart';
import '../../data/models/project_model.dart';
import '../../data/models/track_model.dart';
import 'ffmpeg_exporter_stub.dart'
    if (dart.library.io) 'ffmpeg_exporter_io.dart';
import 'hald_lut_generator.dart';

export 'ffmpeg_exporter_stub.dart'
    if (dart.library.io) 'ffmpeg_exporter_io.dart';

enum ExportCodec {
  h264('H.264 (AVC)', 'libx264'),
  h265('H.265 (HEVC)', 'libx265');

  const ExportCodec(this.label, this.ffmpegEncoder);
  final String label;
  final String ffmpegEncoder;
}

class FFmpegPipelinePlan {
  const FFmpegPipelinePlan({
    required this.command,
    required this.filterComplex,
    required this.cubeFiles,
    required this.outputFileName,
  });

  final String command;
  final String filterComplex;
  final Map<String, String> cubeFiles;
  final String outputFileName;
}

/// Builds a multi-track FFmpeg `-filter_complex` pipeline supporting clip `trim`,
/// `setpts`/`atempo` speed scaling, `eq` color adjustments, `lut3d` `.cube` LUTs,
/// `amix` BGM audio mixing, and H.264/H.265 encoding.
class FFmpegExportPipeline {
  FFmpegExportPipeline._();

  static FFmpegPipelinePlan buildPlan(
    ProjectModel project, {
    ExportCodec codec = ExportCodec.h264,
    int crf = 18,
  }) {
    final res = project.resolutionPreset;
    final targetW = project.aspectRatio == AspectRatioMode.landscape16x9
        ? res.width
        : (res.height * 9 / 16).round() & ~1;
    final targetH = project.aspectRatio == AspectRatioMode.landscape16x9
        ? res.height
        : res.height;

    final v1Clips = project.getTrack(TrackKind.mainVideo)?.clips ?? const [];
    final audioClips = project.getTrack(TrackKind.audio)?.clips ?? const [];

    final inputs = <String>[];
    final filters = <String>[];
    final cubeFiles = <String, String>{};
    final vOutLabels = <String>[];
    var inputIndex = 0;

    for (var i = 0; i < v1Clips.length; i++) {
      final clip = v1Clips[i];
      final sourcePath = clip.isSample || clip.mediaPath.isEmpty
          ? '{{SAMPLE_INPUT}}_${clip.id}.mp4'
          : clip.mediaPath;
      inputs.add('-i "$sourcePath"');

      final chain = <String>[
        'trim=start=${clip.sourceStartSeconds.toStringAsFixed(3)}:duration=${(clip.durationSeconds * clip.speed).toStringAsFixed(3)}',
        'setpts=(PTS-STARTPTS)/${clip.speed.toStringAsFixed(3)}',
        'scale=$targetW:$targetH:force_original_aspect_ratio=decrease',
        'pad=$targetW:$targetH:(ow-iw)/2:(oh-ih)/2:color=black',
        'fps=${res.fps}',
      ];

      final grade = clip.colorGrade;
      // Map exposure stops (-2..2) conservatively to FFmpeg eq brightness (-0.4..0.4)
      final brightness = (grade.exposure * 0.18).clamp(-1.0, 1.0);
      if (brightness.abs() > 0.005 ||
          (grade.contrast - 1.0).abs() > 0.005 ||
          (grade.saturation - 1.0).abs() > 0.005) {
        chain.add(
          'eq=brightness=${brightness.toStringAsFixed(3)}:contrast=${grade.contrast.toStringAsFixed(3)}:saturation=${grade.saturation.toStringAsFixed(3)}',
        );
      }

      // 3-Way color wheels approximation via FFmpeg colorbalance
      final sh = grade.shadows.toRgbOffset(strength: 0.28);
      final md = grade.midtones.toRgbOffset(strength: 0.28);
      final hi = grade.highlights.toRgbOffset(strength: 0.28);
      if (!grade.isNeutral &&
          (sh.any((v) => v.abs() > 0.005) ||
              md.any((v) => v.abs() > 0.005) ||
              hi.any((v) => v.abs() > 0.005))) {
        chain.add(
          'colorbalance=rs=${sh[0].toStringAsFixed(3)}:gs=${sh[1].toStringAsFixed(3)}:bs=${sh[2].toStringAsFixed(3)}:'
          'rm=${md[0].toStringAsFixed(3)}:gm=${md[1].toStringAsFixed(3)}:bm=${md[2].toStringAsFixed(3)}:'
          'rh=${hi[0].toStringAsFixed(3)}:gh=${hi[1].toStringAsFixed(3)}:bh=${hi[2].toStringAsFixed(3)}',
        );
      }

      if (grade.lutPreset != LutPreset.none && grade.lutIntensity > 0.01) {
        cubeFiles[grade.lutPreset.cubeFileName] =
            HaldLutGenerator.buildCubeContent(grade.lutPreset);
        chain.add('lut3d=file={{LUT_DIR}}/${grade.lutPreset.cubeFileName}');
      }

      if (grade.vignette > 0.01) {
        final angle = (grade.vignette * 1.1).clamp(0.05, 1.2);
        chain.add('vignette=angle=${angle.toStringAsFixed(3)}');
      }

      final outLabel = '[v$i]';
      filters.add('[$inputIndex:v]${chain.join(',')}$outLabel');
      vOutLabels.add(outLabel);
      inputIndex++;
    }

    var finalVideoLabel = '[vout]';
    if (vOutLabels.isNotEmpty) {
      filters.add(
        '${vOutLabels.join()}concat=n=${vOutLabels.length}:v=1:a=0$finalVideoLabel',
      );
    } else {
      filters.add(
        'color=c=black:s=${targetW}x$targetH:d=${project.totalDurationSeconds.toStringAsFixed(2)}$finalVideoLabel',
      );
    }

    // Audio track chain with atempo, volume, and amix
    final aOutLabels = <String>[];
    for (var j = 0; j < audioClips.length; j++) {
      final aClip = audioClips[j];
      final sourcePath = aClip.isSample || aClip.mediaPath.isEmpty
          ? '{{SAMPLE_INPUT}}_${aClip.id}.wav'
          : aClip.mediaPath;
      inputs.add('-i "$sourcePath"');

      final aChain = <String>[
        'atrim=start=${aClip.sourceStartSeconds.toStringAsFixed(3)}:duration=${aClip.durationSeconds.toStringAsFixed(3)}',
        'asetpts=PTS-STARTPTS',
        ..._buildAtempoFilters(aClip.speed),
        'volume=${aClip.volume.toStringAsFixed(2)}',
      ];
      if (aClip.voiceDenoiseAmount > 0.05) {
        final nr = (aClip.voiceDenoiseAmount * 24).round().clamp(1, 24);
        aChain.add('afftdn=nr=$nr');
      }
      final aLabel = '[a$j]';
      filters.add('[$inputIndex:a]${aChain.join(',')}$aLabel');
      aOutLabels.add(aLabel);
      inputIndex++;
    }

    String audioMapFlag = '';
    if (aOutLabels.length > 1) {
      filters.add(
        '${aOutLabels.join()}amix=inputs=${aOutLabels.length}:duration=longest[aout]',
      );
      audioMapFlag = '-map "[aout]"';
    } else if (aOutLabels.length == 1) {
      audioMapFlag = '-map "${aOutLabels.first}"';
    }

    final filterComplex = filters.join('; ');
    final safeTitle = project.title
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .toLowerCase();
    final outFile = '${safeTitle}_${targetW}x${targetH}_${res.fps}fps.mp4';

    final command = [
      '-y',
      ...inputs,
      '-filter_complex "$filterComplex"',
      '-map "$finalVideoLabel"',
      if (audioMapFlag.isNotEmpty) audioMapFlag,
      '-c:v ${codec.ffmpegEncoder}',
      '-crf $crf',
      '-pix_fmt yuv420p',
      '-c:a aac -b:a 256k',
      '-movflags +faststart',
      '"{{OUTPUT_PATH}}"',
    ].join(' ');

    return FFmpegPipelinePlan(
      command: command,
      filterComplex: filterComplex,
      cubeFiles: cubeFiles,
      outputFileName: outFile,
    );
  }

  /// FFmpeg `atempo` supports 0.5..2.0 per filter node; chain nodes for wider speeds.
  static List<String> _buildAtempoFilters(double speed) {
    if ((speed - 1.0).abs() < 0.01) return const [];
    final filters = <String>[];
    var remaining = speed.clamp(0.25, 4.0);
    while (remaining > 2.0) {
      filters.add('atempo=2.0');
      remaining /= 2.0;
    }
    while (remaining < 0.5) {
      filters.add('atempo=0.5');
      remaining /= 0.5;
    }
    filters.add('atempo=${remaining.toStringAsFixed(3)}');
    return filters;
  }

  static Future<ExportExecutionResult> executeExport(
    ProjectModel project, {
    required ExportCodec codec,
    required ExportProgressCallback onProgress,
  }) {
    final plan = buildPlan(project, codec: codec);
    return runPlatformFFmpegExport(
      ffmpegCommand: plan.command,
      totalDurationSeconds: project.totalDurationSeconds,
      outputFileName: plan.outputFileName,
      cubeFilesToWrite: plan.cubeFiles,
      onProgress: onProgress,
    );
  }
}
