import '../../data/models/project_model.dart';

/// Command-pattern snapshot entry storing serialized ProjectModel JSON state
/// for deterministic Undo/Redo across timeline, color grading, and VFX edits.
class EditorSnapshotCommand {
  const EditorSnapshotCommand({
    required this.label,
    required this.beforeJson,
    required this.afterJson,
    required this.playheadSeconds,
    required this.selectedClipId,
  });

  final String label;
  final String beforeJson;
  final String afterJson;
  final double playheadSeconds;
  final String? selectedClipId;

  ProjectModel restoreBefore() => ProjectModel.fromJsonString(beforeJson);
  ProjectModel restoreAfter() => ProjectModel.fromJsonString(afterJson);
}
