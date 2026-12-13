import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/editor_controller.dart';
import '../../core/theme/studio_theme.dart';
import '../../data/models/clip_model.dart';

/// Contextual bottom dock for CUT mode:
/// Split, Speed, AI Cutout, Auto Captions, Text, Overlay (PIP), Transitions, Ripple Delete.
class CutToolDock extends ConsumerStatefulWidget {
  const CutToolDock({super.key});

  @override
  ConsumerState<CutToolDock> createState() => _CutToolDockState();
}

class _CutToolDockState extends ConsumerState<CutToolDock> {
  bool _showSpeedPanel = false;
  bool _showTransitionPanel = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorControllerProvider);
    final controller = ref.read(editorControllerProvider.notifier);
    final activeClip = state.selectedClip ?? state.activeGradingClip;

    return Container(
      color: StudioTheme.panelSurface,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_showSpeedPanel && activeClip != null)
            _InlineSpeedBar(
              speed: activeClip.speed,
              onChanged: controller.updateSelectedClipSpeed,
              onClose: () => setState(() => _showSpeedPanel = false),
            )
          else if (_showTransitionPanel && activeClip != null)
            _InlineTransitionBar(
              current: activeClip.transitionIn,
              onSelected: controller.setSelectedTransition,
              onClose: () => setState(() => _showTransitionPanel = false),
            ),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _DockActionCard(
                  icon: Icons.content_cut_rounded,
                  label: 'Split',
                  accentColor: StudioTheme.crimsonRed,
                  onTap: controller.splitAtPlayhead,
                ),
                _DockActionCard(
                  icon: Icons.speed_rounded,
                  label: 'Speed',
                  badge: activeClip != null
                      ? '${activeClip.speed.toStringAsFixed(1)}x'
                      : null,
                  isActive: _showSpeedPanel,
                  onTap: () => setState(() {
                    _showSpeedPanel = !_showSpeedPanel;
                    _showTransitionPanel = false;
                  }),
                ),
                _DockActionCard(
                  icon: Icons.person_pin_rounded,
                  label: 'AI Cutout',
                  isActive: activeClip?.hasAiCutout ?? false,
                  onTap: controller.toggleAiCutout,
                ),
                _DockActionCard(
                  icon: Icons.subtitles_rounded,
                  label: 'Auto Captions',
                  isActive: activeClip?.hasAutoCaptions ?? false,
                  onTap: controller.toggleAutoCaptions,
                ),
                _DockActionCard(
                  icon: Icons.text_fields_rounded,
                  label: 'Text',
                  onTap: () => _openTextPrompt(context, controller),
                ),
                _DockActionCard(
                  icon: Icons.picture_in_picture_alt_rounded,
                  label: 'Overlay (PIP)',
                  onTap: controller.addPipOverlay,
                ),
                _DockActionCard(
                  icon: Icons.auto_awesome_motion_rounded,
                  label: 'Transitions',
                  badge: activeClip != null &&
                          activeClip.transitionIn != TransitionType.none
                      ? activeClip.transitionIn.label
                      : null,
                  isActive: _showTransitionPanel,
                  onTap: () => setState(() {
                    _showTransitionPanel = !_showTransitionPanel;
                    _showSpeedPanel = false;
                  }),
                ),
                _DockActionCard(
                  icon: Icons.delete_sweep_rounded,
                  label: 'Ripple Delete',
                  accentColor: const Color(0xFFFF6B6B),
                  onTap: controller.rippleDeleteSelectedClip,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openTextPrompt(
    BuildContext context,
    EditorController controller,
  ) async {
    final textCtrl = TextEditingController(text: 'CINEMA CUT // 24P');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StudioTheme.panelElevated,
        title: const Text(
          'Add Title Overlay (V2)',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          style: const TextStyle(color: StudioTheme.textPrimary),
          decoration: const InputDecoration(
            hintText: 'Enter title text...',
            filled: true,
            fillColor: StudioTheme.scaffoldBg,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: StudioTheme.crimsonRed,
            ),
            onPressed: () => Navigator.pop(ctx, textCtrl.text),
            child: const Text('Add to V2'),
          ),
        ],
      ),
    );
    textCtrl.dispose();
    if (result != null) {
      controller.addTextOverlay(result);
    }
  }
}

class _DockActionCard extends StatelessWidget {
  const _DockActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
    this.accentColor,
    this.badge,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;
  final Color? accentColor;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final effectiveAccent = accentColor ?? StudioTheme.amberGold;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          width: 82,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: isActive
                ? effectiveAccent.withValues(alpha: 0.16)
                : StudioTheme.panelElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? effectiveAccent : StudioTheme.panelBorder,
              width: isActive ? 1.4 : 1.0,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    size: 21,
                    color: isActive
                        ? effectiveAccent
                        : (accentColor ?? StudioTheme.textPrimary),
                  ),
                  if (badge != null)
                    Positioned(
                      right: -14,
                      top: -5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: StudioTheme.crimsonRed,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          badge!,
                          style: StudioTheme.tabularMono.copyWith(
                            fontSize: 8,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: isActive
                      ? StudioTheme.textPrimary
                      : StudioTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineSpeedBar extends StatelessWidget {
  const _InlineSpeedBar({
    required this.speed,
    required this.onChanged,
    required this.onClose,
  });

  final double speed;
  final ValueChanged<double> onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: StudioTheme.scaffoldBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: StudioTheme.panelBorder),
      ),
      child: Row(
        children: [
          const Text(
            'CLIP SPEED',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: StudioTheme.textSecondary,
            ),
          ),
          Expanded(
            child: Slider(
              value: speed.clamp(0.25, 4.0),
              min: 0.25,
              max: 4.0,
              divisions: 15,
              onChanged: onChanged,
            ),
          ),
          Text(
            '${speed.toStringAsFixed(2)}x',
            style: StudioTheme.tabularMono.copyWith(
              fontSize: 11,
              color: StudioTheme.amberGold,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: onClose,
            child: const Icon(Icons.close_rounded,
                size: 16, color: StudioTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _InlineTransitionBar extends StatelessWidget {
  const _InlineTransitionBar({
    required this.current,
    required this.onSelected,
    required this.onClose,
  });

  final TransitionType current;
  final ValueChanged<TransitionType> onSelected;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: StudioTheme.scaffoldBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: StudioTheme.panelBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: TransitionType.values.map((t) {
                final selected = t == current;
                return Padding(
                  padding: const EdgeInsets.only(right: 6, top: 4, bottom: 4),
                  child: ChoiceChip(
                    label: Text(
                      t.label,
                      style: TextStyle(
                        fontSize: 10,
                        color: selected
                            ? Colors.white
                            : StudioTheme.textSecondary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: StudioTheme.crimsonRed,
                    backgroundColor: StudioTheme.panelElevated,
                    side: BorderSide.none,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => onSelected(t),
                  ),
                );
              }).toList(),
            ),
          ),
          InkWell(
            onTap: onClose,
            child: const Icon(Icons.close_rounded,
                size: 16, color: StudioTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}
