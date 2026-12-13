/// SMPTE-style timecode formatting utilities with zero-padded tabular digits.
class TimecodeFormatter {
  TimecodeFormatter._();

  /// Formats [seconds] into `HH:MM:SS:FF` at the project [fps].
  static String format(double seconds, {int fps = 24}) {
    final safeSeconds = seconds.isNaN || seconds < 0 ? 0.0 : seconds;
    final safeFps = fps <= 0 ? 24 : fps;
    final totalFrames = (safeSeconds * safeFps).round();

    final frames = totalFrames % safeFps;
    final totalSecs = totalFrames ~/ safeFps;
    final secs = totalSecs % 60;
    final mins = (totalSecs ~/ 60) % 60;
    final hours = totalSecs ~/ 3600;

    return '${_pad2(hours)}:${_pad2(mins)}:${_pad2(secs)}:${_pad2(frames)}';
  }

  /// Formats [seconds] into compact `MM:SS` or `SS.s` for timeline ruler ticks.
  static String formatRulerTick(double seconds) {
    final safe = seconds < 0 ? 0.0 : seconds;
    final totalSecs = safe.floor();
    final mins = totalSecs ~/ 60;
    final secs = totalSecs % 60;
    if (mins > 0) {
      return '${_pad2(mins)}:${_pad2(secs)}';
    }
    if ((safe - totalSecs).abs() > 0.05) {
      return '${safe.toStringAsFixed(1)}s';
    }
    return '${_pad2(mins)}:${_pad2(secs)}';
  }

  static String _pad2(int value) => value.toString().padLeft(2, '0');
}
