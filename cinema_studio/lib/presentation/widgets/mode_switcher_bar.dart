import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/editor_controller.dart';
import '../../core/theme/studio_theme.dart';

/// Fixed 44px mode switcher bar:
/// Left: Undo/Redo. Center: Animated segmented pill (`CUT`, `COLOR`, `PRO / VFX`).
/// Right: Add Media (`+`).
class ModeSwitcherBar extends ConsumerWidget {
  const ModeSwitcherBar({
    super.key,
    required this.onAddMediaPressed,
  });

  final VoidCallback onAddMediaPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final controller = ref.read(editorControllerProvider.notifier);

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: StudioTheme.panelSurface,
        border: Border(
          top: BorderSide(color: StudioTheme.panelBorder, width: 1),
          bottom: BorderSide(color: StudioTheme.panelBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Undo / Redo
          _HistoryIconButton(
            icon: Icons.undo_rounded,
            tooltip: state.canUndo
                ? 'Undo: ${state.undoStack.last.label}'
                : 'Nothing to undo',
            enabled: state.canUndo,
            onTap: controller.undo,
          ),
          const SizedBox(width: 2),
          _HistoryIconButton(
            icon: Icons.redo_rounded,
            tooltip: state.canRedo
                ? 'Redo: ${state.redoStack.last.label}'
                : 'Nothing to redo',
            enabled: state.canRedo,
            onTap: controller.redo,
          ),
          const Spacer(),
          // Animated 3-Mode Segmented Pill Switcher
          Container(
            height: 30,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: StudioTheme.scaffoldBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: StudioTheme.panelBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: EditorMode.values.map((mode) {
                final isSelected = state.mode == mode;
                return GestureDetector(
                  onTap: () => controller.setMode(mode),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? StudioTheme.crimsonRed
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(
                      mode.label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: isSelected
                            ? Colors.white
                            : StudioTheme.textSecondary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const Spacer(),
          // Add Media (+)
          Tooltip(
            message: 'Add Media to Timeline',
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onAddMediaPressed,
              child: Container(
                width: 32,
                height: 30,
                decoration: BoxDecoration(
                  color: StudioTheme.panelElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: StudioTheme.panelBorder),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  size: 19,
                  color: StudioTheme.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryIconButton extends StatelessWidget {
  const _HistoryIconButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            icon,
            size: 18,
            color: enabled ? StudioTheme.textPrimary : StudioTheme.textMuted,
          ),
        ),
      ),
    );
  }
}
