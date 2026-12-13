import 'package:flutter/material.dart';

import '../../core/engine/ffmpeg_export_pipeline.dart';
import '../../core/theme/studio_theme.dart';
import '../../data/models/project_model.dart';

/// Real-time export modal showing H.264/H.265 codec options, live FFmpeg
/// progress bar, and the compiled `-filter_complex` pipeline.
class ExportModal extends StatefulWidget {
  const ExportModal({super.key, required this.project});

  final ProjectModel project;

  @override
  State<ExportModal> createState() => _ExportModalState();
}

class _ExportModalState extends State<ExportModal> {
  ExportCodec _codec = ExportCodec.h264;
  bool _isExporting = false;
  double _progress = 0.0;
  String _stage = 'Ready to render';
  ExportExecutionResult? _result;

  Future<void> _startExport() async {
    setState(() {
      _isExporting = true;
      _progress = 0.02;
      _stage = 'Preparing filter graph...';
      _result = null;
    });

    final result = await FFmpegExportPipeline.executeExport(
      widget.project,
      codec: _codec,
      onProgress: (p, stage) {
        if (mounted) {
          setState(() {
            _progress = p;
            _stage = stage;
          });
        }
      },
    );

    if (mounted) {
      setState(() {
        _isExporting = false;
        _progress = result.success ? 1.0 : _progress;
        _stage = result.message;
        _result = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = FFmpegExportPipeline.buildPlan(widget.project, codec: _codec);

    return Dialog(
      backgroundColor: StudioTheme.panelSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: StudioTheme.panelBorder),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.movie_creation_outlined,
                    color: StudioTheme.crimsonRed,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Export Master • ${widget.project.resolutionPreset.badgeLabel}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: StudioTheme.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _isExporting ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Codec selector
              Row(
                children: ExportCodec.values.map((codec) {
                  final selected = codec == _codec;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: codec == ExportCodec.h264 ? 8 : 0,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: _isExporting
                            ? null
                            : () => setState(() => _codec = codec),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? StudioTheme.crimsonRed.withValues(alpha: 0.18)
                                : StudioTheme.panelElevated,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: selected
                                  ? StudioTheme.crimsonRed
                                  : StudioTheme.panelBorder,
                            ),
                          ),
                          child: Text(
                            codec.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : StudioTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              // Filter Complex Preview
              const Text(
                'FFMPEG -FILTER_COMPLEX GRAPH',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: StudioTheme.textMuted,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 5),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 96),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: StudioTheme.scaffoldBg,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: StudioTheme.panelBorder),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    plan.filterComplex,
                    style: StudioTheme.tabularMono.copyWith(
                      fontSize: 10,
                      color: StudioTheme.tealWaveform,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Progress Bar & Status
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _isExporting || _result != null ? _progress : 0.0,
                  minHeight: 7,
                  backgroundColor: StudioTheme.panelElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _result != null && _result!.success
                        ? StudioTheme.tealWaveform
                        : StudioTheme.crimsonRed,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _stage,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: StudioTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(_progress * 100).round()}%',
                    style: StudioTheme.tabularMono.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: StudioTheme.amberGold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isExporting ? null : () => Navigator.pop(context),
                    child: Text(_result != null ? 'Done' : 'Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _isExporting ? null : _startExport,
                    style: FilledButton.styleFrom(
                      backgroundColor: StudioTheme.crimsonRed,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.bolt_rounded, size: 17),
                    label: Text(
                      _isExporting ? 'Rendering...' : 'Render Master',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
