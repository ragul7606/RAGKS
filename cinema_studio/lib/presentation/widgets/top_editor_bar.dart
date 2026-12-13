import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/editor_controller.dart';
import '../../core/theme/studio_theme.dart';
import '../../data/models/project_model.dart';

/// Fixed 50px studio header bar with back navigation, inline editable project title,
/// tappable resolution/FPS badge, and crimson Export button.
class TopEditorBar extends ConsumerStatefulWidget {
  const TopEditorBar({
    super.key,
    required this.onExportPressed,
  });

  final VoidCallback onExportPressed;

  @override
  ConsumerState<TopEditorBar> createState() => _TopEditorBarState();
}

class _TopEditorBarState extends ConsumerState<TopEditorBar> {
  bool _isEditingTitle = false;
  late TextEditingController _titleController;
  late FocusNode _titleFocus;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _titleFocus = FocusNode()
      ..addListener(() {
        if (!_titleFocus.hasFocus && _isEditingTitle) {
          _commitTitle();
        }
      });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _startEditing(String currentTitle) {
    _titleController.text = currentTitle;
    setState(() => _isEditingTitle = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _titleFocus.requestFocus();
    });
  }

  void _commitTitle() {
    ref.read(editorControllerProvider.notifier).renameProject(_titleController.text);
    if (mounted) {
      setState(() => _isEditingTitle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final project = ref.watch(editorControllerProvider.select((s) => s.project));
    final controller = ref.read(editorControllerProvider.notifier);

    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: StudioTheme.panelSurface,
        border: Border(
          bottom: BorderSide(color: StudioTheme.panelBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Projects',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Active cinema project workspace'),
                  duration: Duration(milliseconds: 1400),
                ),
              );
            },
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: StudioTheme.textPrimary,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _isEditingTitle
                ? TextField(
                    controller: _titleController,
                    focusNode: _titleFocus,
                    style: const TextStyle(
                      color: StudioTheme.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      filled: true,
                      fillColor: StudioTheme.scaffoldBg,
                      border: OutlineInputBorder(
                        borderSide: BorderSide(color: StudioTheme.amberGold),
                      ),
                    ),
                    onSubmitted: (_) => _commitTitle(),
                  )
                : InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _startEditing(project.title),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              project.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: StudioTheme.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.edit_outlined,
                            size: 13,
                            color: StudioTheme.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 6),
          PopupMenuButton<ResolutionPreset>(
            tooltip: 'Output Resolution & FPS',
            color: StudioTheme.panelElevated,
            onSelected: controller.setResolutionPreset,
            itemBuilder: (context) => ResolutionPreset.values
                .map(
                  (preset) => PopupMenuItem<ResolutionPreset>(
                    value: preset,
                    child: Row(
                      children: [
                        Icon(
                          preset == project.resolutionPreset
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked,
                          size: 16,
                          color: preset == project.resolutionPreset
                              ? StudioTheme.crimsonRed
                              : StudioTheme.textMuted,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          preset.badgeLabel,
                          style: StudioTheme.tabularMono.copyWith(
                            fontSize: 12,
                            color: StudioTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: StudioTheme.panelElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: StudioTheme.panelBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    project.resolutionPreset.badgeLabel,
                    style: StudioTheme.tabularMono.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: StudioTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 3),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 14,
                    color: StudioTheme.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 32,
            child: FilledButton.icon(
              onPressed: widget.onExportPressed,
              style: FilledButton.styleFrom(
                backgroundColor: StudioTheme.crimsonRed,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
              icon: const Icon(Icons.ios_share_rounded, size: 15),
              label: const Text(
                'Export',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
