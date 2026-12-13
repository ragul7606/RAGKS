import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/editor_controller.dart';
import '../../core/theme/studio_theme.dart';
import '../../data/models/clip_model.dart';
import '../../data/models/track_model.dart';

/// Modal sheet to import device video/audio via FilePicker or insert sample cinema clips.
class MediaPickerModal extends ConsumerWidget {
  const MediaPickerModal({super.key});

  Future<void> _pickLocalFile(
    BuildContext context,
    EditorController controller,
  ) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.media,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      final ext = (file.extension ?? '').toLowerCase();
      final isAudio = ['mp3', 'wav', 'aac', 'm4a', 'flac'].contains(ext);
      controller.addMediaClip(
        name: file.name,
        trackKind: isAudio ? TrackKind.audio : TrackKind.mainVideo,
        mediaPath: file.path ?? file.name,
        isSample: false,
        durationSeconds: 5.0,
      );
      if (context.mounted) Navigator.pop(context);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Using sample cinema bin instead.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(editorControllerProvider.notifier);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      decoration: const BoxDecoration(
        color: StudioTheme.panelSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        border: Border(top: BorderSide(color: StudioTheme.panelBorder)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Add Media to Timeline',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: StudioTheme.textPrimary,
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: () => _pickLocalFile(context, controller),
                style: FilledButton.styleFrom(
                  backgroundColor: StudioTheme.crimsonRed,
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.folder_open_rounded, size: 16),
                label: const Text('Browse Device', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'STUDIO SAMPLE MEDIA BIN',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: StudioTheme.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SampleMediaTile(
                icon: Icons.videocam_rounded,
                title: 'Shibuya_Rain_B_Roll.mov',
                subtitle: 'V1 • 4.0s • 4K',
                accent: StudioTheme.amberGold,
                onTap: () {
                  controller.addMediaClip(
                    name: 'Shibuya_Rain_B_Roll.mov',
                    trackKind: TrackKind.mainVideo,
                    sampleStyle: SampleSceneStyle.neonStreet,
                    durationSeconds: 4.0,
                  );
                  Navigator.pop(context);
                },
              ),
              _SampleMediaTile(
                icon: Icons.landscape_rounded,
                title: 'Alpine_Glacier_Aerial.mov',
                subtitle: 'V1 • 4.5s • 4K',
                accent: StudioTheme.amberGold,
                onTap: () {
                  controller.addMediaClip(
                    name: 'Alpine_Glacier_Aerial.mov',
                    trackKind: TrackKind.mainVideo,
                    sampleStyle: SampleSceneStyle.alpineDrone,
                    durationSeconds: 4.5,
                  );
                  Navigator.pop(context);
                },
              ),
              _SampleMediaTile(
                icon: Icons.layers_rounded,
                title: 'Golden_Portrait_PIP.mov',
                subtitle: 'V2 Overlay • 3.5s',
                accent: const Color(0xFFAB7DFF),
                onTap: () {
                  controller.addMediaClip(
                    name: 'Golden_Portrait_PIP.mov',
                    trackKind: TrackKind.overlay,
                    sampleStyle: SampleSceneStyle.goldenPortrait,
                    durationSeconds: 3.5,
                  );
                  Navigator.pop(context);
                },
              ),
              _SampleMediaTile(
                icon: Icons.audiotrack_rounded,
                title: 'Sub_Pulse_Stem.wav',
                subtitle: 'A1 Audio • 5.0s',
                accent: StudioTheme.tealWaveform,
                onTap: () {
                  controller.addMediaClip(
                    name: 'Sub_Pulse_Stem.wav',
                    trackKind: TrackKind.audio,
                    sampleStyle: SampleSceneStyle.synthPulse,
                    durationSeconds: 5.0,
                  );
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SampleMediaTile extends StatelessWidget {
  const _SampleMediaTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        width: 170,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: StudioTheme.panelElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: StudioTheme.panelBorder),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: StudioTheme.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: StudioTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
