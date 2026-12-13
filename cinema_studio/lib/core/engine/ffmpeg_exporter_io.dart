import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_full_gpl/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_full_gpl/return_code.dart';
import 'package:path_provider/path_provider.dart';

typedef ExportProgressCallback = void Function(double progress, String stage);

class ExportExecutionResult {
  const ExportExecutionResult({
    required this.success,
    required this.outputPath,
    required this.executedCommand,
    required this.usedNativeFFmpeg,
    required this.message,
  });

  final bool success;
  final String outputPath;
  final String executedCommand;
  final bool usedNativeFFmpeg;
  final String message;
}

/// Runs FFmpegKit on supported mobile platforms and the installed FFmpeg
/// executable on Windows. Windows builds must ship ffmpeg.exe beside the app
/// or have FFmpeg available on PATH.
/// Splits a command line into argv without invoking cmd.exe. Quoted paths and
/// filter graphs stay in one argument; no shell expansion is performed.
List<String> _splitCommandLine(String command) {
  final args = <String>[];
  final current = StringBuffer();
  var quoted = false;
  for (var i = 0; i < command.length; i++) {
    final char = command[i];
    if (char == '"') {
      quoted = !quoted;
    } else if (char.trim().isEmpty && !quoted) {
      if (current.isNotEmpty) {
        args.add(current.toString());
        current.clear();
      }
    } else {
      current.write(char);
    }
  }
  if (current.isNotEmpty) args.add(current.toString());
  return args;
}

Future<ExportExecutionResult> runPlatformFFmpegExport({
  required String ffmpegCommand,
  required double totalDurationSeconds,
  required String outputFileName,
  required Map<String, String> cubeFilesToWrite,
  required ExportProgressCallback onProgress,
}) async {
  final tempDir = await getTemporaryDirectory();
  final exportDir = await getApplicationDocumentsDirectory();
  var resolvedCmd = ffmpegCommand.replaceAll(
    '{{LUT_DIR}}',
    tempDir.path.replaceAll('\\', '/'),
  );
  final outPath = '${exportDir.path}/$outputFileName';
  resolvedCmd = resolvedCmd.replaceAll(
    '{{OUTPUT_PATH}}',
    outPath.replaceAll('\\', '/'),
  );

  for (final entry in cubeFilesToWrite.entries) {
    await File('${tempDir.path}${Platform.pathSeparator}${entry.key}')
        .writeAsString(entry.value);
  }

  final hasPhysicalInputs = resolvedCmd.contains(' -i ') &&
      !resolvedCmd.contains('{{SAMPLE_INPUT}}');

  if (Platform.isWindows) {
    if (!hasPhysicalInputs) {
      return ExportExecutionResult(
        success: false,
        outputPath: outPath,
        executedCommand: resolvedCmd,
        usedNativeFFmpeg: false,
        message: 'Import real video/audio files before rendering. Sample timeline clips are previews, not source media.',
      );
    }
    onProgress(0.02, 'Starting Windows FFmpeg renderer...');
    try {
      final process = await Process.start(
        'ffmpeg',
        _splitCommandLine(resolvedCmd),
        runInShell: false,
      );
      final totalMs = (totalDurationSeconds * 1000).clamp(1000, 3600000);
      final stderrSubscription = process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        final match = RegExp(r'time=(\d+):(\d+):(\d+(?:\.\d+)?)').firstMatch(line);
        if (match != null) {
          final seconds = int.parse(match.group(1)!) * 3600 +
              int.parse(match.group(2)!) * 60 +
              double.parse(match.group(3)!);
          final progress = (seconds * 1000 / totalMs).clamp(0.02, 0.98);
          onProgress(progress, 'Windows FFmpeg encoding (${(progress * 100).round()}%)...');
        }
      });
      final stdoutSubscription = process.stdout.listen((_) {});
      final exitCode = await process.exitCode;
      await stderrSubscription.cancel();
      await stdoutSubscription.cancel();
      final success = exitCode == 0 && await File(outPath).exists();
      return ExportExecutionResult(
        success: success,
        outputPath: outPath,
        executedCommand: 'ffmpeg $resolvedCmd',
        usedNativeFFmpeg: true,
        message: success
            ? 'Video exported successfully: $outPath'
            : 'FFmpeg exited with code $exitCode. Check that FFmpeg is installed and the source files are valid.',
      );
    } on ProcessException catch (error) {
      return ExportExecutionResult(
        success: false,
        outputPath: outPath,
        executedCommand: 'ffmpeg $resolvedCmd',
        usedNativeFFmpeg: false,
        message: 'FFmpeg was not found on PATH. Install FFmpeg and restart RAGKS Studio. ${error.message}',
      );
    }
  }

  // Procedural demo clips are not real source files. Do not claim a rendered
  // movie was created when only a sample timeline is selected.
  if (!hasPhysicalInputs) {
    const steps = 18;
    for (var i = 1; i <= steps; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 90));
      onProgress(i / steps, 'Preparing sample timeline (${(i * 100 ~/ steps)}%)...');
    }
    return ExportExecutionResult(
      success: false,
      outputPath: outPath,
      executedCommand: resolvedCmd,
      usedNativeFFmpeg: false,
      message: 'Sample timeline verified, but no video file was rendered. Import real media to export.',
    );
  }

  if (!(Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) {
    return ExportExecutionResult(
      success: false,
      outputPath: outPath,
      executedCommand: resolvedCmd,
      usedNativeFFmpeg: false,
      message: 'FFmpeg export is not configured for this platform.',
    );
  }

  final completer = Completer<ExportExecutionResult>();
  final totalMs = (totalDurationSeconds * 1000).clamp(1000, 3600000);
  onProgress(0.05, 'Initializing Hardware Encoder...');
  await FFmpegKit.executeAsync(
    resolvedCmd,
    (session) async {
      final returnCode = await session.getReturnCode();
      final success = ReturnCode.isSuccess(returnCode);
      final logs = await session.getOutput();
      if (!completer.isCompleted) {
        completer.complete(ExportExecutionResult(
          success: success,
          outputPath: outPath,
          executedCommand: resolvedCmd,
          usedNativeFFmpeg: true,
          message: success
              ? 'Exported master to $outPath'
              : 'FFmpeg failed (${returnCode?.getValue()}): ${logs ?? ''}',
        ));
      }
    },
    null,
    (statistics) {
      final timeMs = statistics.getTime();
      if (timeMs > 0) {
        final progress = (timeMs / totalMs).clamp(0.05, 0.98);
        onProgress(progress, 'Hardware Encoding (${(progress * 100).round()}%)...');
      }
    },
  );
  return completer.future;
}
