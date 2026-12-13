import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/editor_controller.dart';
import '../../core/theme/studio_theme.dart';
import '../widgets/color_tool_dock.dart';
import '../widgets/cut_tool_dock.dart';
import '../widgets/export_modal.dart';
import '../widgets/media_picker_modal.dart';
import '../widgets/mode_switcher_bar.dart';
import '../widgets/multi_track_timeline.dart';
import '../widgets/preview_canvas.dart';
import '../widgets/pro_vfx_tool_dock.dart';
import '../widgets/top_editor_bar.dart';

/// Primary 3-mode cinema editing workstation combining fast mobile ergonomics
/// with multi-track precision and real-time 3-way color grading.
class MasterEditorScreen extends ConsumerWidget {
  const MasterEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);

    return Scaffold(
      backgroundColor: StudioTheme.scaffoldBg,
      body: SafeArea(
        child: Stack(
          children: [
            if (state.isFullscreen)
              const Positioned.fill(child: PreviewCanvas())
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  const topBarHeight = 50.0;
                  const modeBarHeight = 44.0;
                  final flexHeight = (constraints.maxHeight -
                          topBarHeight -
                          modeBarHeight)
                      .clamp(280.0, 4000.0);

                  // Dynamic space allocation:
                  // - Preview Canvas: 45%
                  // - Timeline: 35% (CUT / PRO-VFX) or 15% (COLOR collapsed mini filmstrip)
                  // - Contextual Bottom Dock: 20% (CUT / PRO-VFX) or 40% (COLOR grading)
                  final previewHeight = flexHeight * 0.45;
                  final isColor = state.mode == EditorMode.color;
                  final timelineHeight =
                      flexHeight * (isColor ? 0.15 : 0.35);
                  final dockHeight = flexHeight * (isColor ? 0.40 : 0.20);

                  return Column(
                    children: [
                      TopEditorBar(
                        onExportPressed: () {
                          showDialog<void>(
                            context: context,
                            barrierDismissible: false,
                            builder: (_) =>
                                ExportModal(project: state.project),
                          );
                        },
                      ),
                      SizedBox(
                        height: previewHeight,
                        width: double.infinity,
                        child: const PreviewCanvas(),
                      ),
                      ModeSwitcherBar(
                        onAddMediaPressed: () {
                          showModalBottomSheet<void>(
                            context: context,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const MediaPickerModal(),
                          );
                        },
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        height: timelineHeight,
                        width: double.infinity,
                        child: const MultiTrackTimeline(),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        height: dockHeight,
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: StudioTheme.panelBorder,
                              width: 1,
                            ),
                          ),
                        ),
                        child: switch (state.mode) {
                          EditorMode.cut => const CutToolDock(),
                          EditorMode.color => const ColorToolDock(),
                          EditorMode.proVfx => const ProVfxToolDock(),
                        },
                      ),
                    ],
                  );
                },
              ),

            // Subtle floating action toast
            if (state.statusToast != null && !state.isFullscreen)
              Positioned(
                top: 58,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: StudioTheme.panelElevated.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: StudioTheme.amberGold.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        state.statusToast!,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: StudioTheme.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
