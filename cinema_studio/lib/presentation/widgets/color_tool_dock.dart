import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/editor_controller.dart';
import '../../core/theme/studio_theme.dart';
import '../../data/models/color_grade_model.dart';
import 'color_wheel_widget.dart';

/// Contextual bottom dock for COLOR mode (40% screen height):
/// Sub-tabs for LUTs, Basic Light, 3-Way Color Wheels, and HSL / Vignette.
class ColorToolDock extends ConsumerWidget {
  const ColorToolDock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorControllerProvider);
    final controller = ref.read(editorControllerProvider.notifier);
    final activeClip = state.activeGradingClip;
    final grade = activeClip?.colorGrade ?? ColorGradeModel.neutral;

    return Container(
      color: StudioTheme.panelSurface,
      child: Column(
        children: [
          // Color Grading Sub-Tab Bar
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: const BoxDecoration(
              color: StudioTheme.scaffoldBg,
              border: Border(
                bottom: BorderSide(color: StudioTheme.panelBorder, width: 0.8),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: ColorDockTab.values.map((tab) {
                      final selected = state.colorTab == tab;
                      return GestureDetector(
                        onTap: () => controller.setColorTab(tab),
                        child: Container(
                          margin: const EdgeInsets.only(right: 6, top: 5, bottom: 5),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? StudioTheme.crimsonRed.withValues(alpha: 0.2)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? StudioTheme.crimsonRed
                                  : StudioTheme.panelBorder,
                            ),
                          ),
                          child: Text(
                            tab.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : StudioTheme.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                TextButton.icon(
                  onPressed: grade.isNeutral
                      ? null
                      : controller.resetAllColorGrading,
                  style: TextButton.styleFrom(
                    foregroundColor: StudioTheme.amberGold,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 14),
                  label: const Text('Reset', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
          ),

          // Sub-Tab Panel Content
          Expanded(
            child: switch (state.colorTab) {
              ColorDockTab.luts => _LutsPanel(
                  grade: grade,
                  onPresetSelected: (preset) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(lutPreset: preset),
                    commitImmediately: true,
                    commitLabel: 'Select LUT ${preset.label}',
                  ),
                  onIntensityDragStart: controller.beginDragSession,
                  onIntensityChanged: (val) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(lutIntensity: val),
                  ),
                  onIntensityDragEnd: () =>
                      controller.commitDragSession('LUT Intensity'),
                ),
              ColorDockTab.basicLight => _BasicLightPanel(
                  grade: grade,
                  onDragStart: controller.beginDragSession,
                  onDragEnd: () => controller.commitDragSession('Basic Light'),
                  onExposure: (v) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(exposure: v),
                  ),
                  onContrast: (v) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(contrast: v),
                  ),
                  onSaturation: (v) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(saturation: v),
                  ),
                ),
              ColorDockTab.colorWheels => _ColorWheelsPanel(
                  grade: grade,
                  onDragStart: controller.beginDragSession,
                  onDragEnd: () => controller.commitDragSession('Color Wheels'),
                  onShadows: (w) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(shadows: w),
                  ),
                  onMidtones: (w) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(midtones: w),
                  ),
                  onHighlights: (w) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(highlights: w),
                  ),
                  onResetWheel: (which) => controller.updateActiveColorGrade(
                    (g) => switch (which) {
                      0 => g.copyWith(shadows: ColorWheelValue.zero),
                      1 => g.copyWith(midtones: ColorWheelValue.zero),
                      _ => g.copyWith(highlights: ColorWheelValue.zero),
                    },
                    commitImmediately: true,
                    commitLabel: 'Reset Color Wheel',
                  ),
                ),
              ColorDockTab.hslVignette => _HslVignettePanel(
                  grade: grade,
                  onDragStart: controller.beginDragSession,
                  onDragEnd: () =>
                      controller.commitDragSession('HSL & Vignette'),
                  onHueShift: (v) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(hueShift: v),
                  ),
                  onSelectiveSat: (v) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(selectiveSaturation: v),
                  ),
                  onVignette: (v) => controller.updateActiveColorGrade(
                    (g) => g.copyWith(vignette: v),
                  ),
                ),
            },
          ),
        ],
      ),
    );
  }
}

class _LutsPanel extends StatelessWidget {
  const _LutsPanel({
    required this.grade,
    required this.onPresetSelected,
    required this.onIntensityDragStart,
    required this.onIntensityChanged,
    required this.onIntensityDragEnd,
  });

  final ColorGradeModel grade;
  final ValueChanged<LutPreset> onPresetSelected;
  final VoidCallback onIntensityDragStart;
  final ValueChanged<double> onIntensityChanged;
  final VoidCallback onIntensityDragEnd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: LutPreset.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final preset = LutPreset.values[index];
                final isSelected = grade.lutPreset == preset;
                return GestureDetector(
                  onTap: () => onPresetSelected(preset),
                  child: Container(
                    width: 92,
                    decoration: BoxDecoration(
                      color: StudioTheme.panelElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? StudioTheme.amberGold
                            : StudioTheme.panelBorder,
                        width: isSelected ? 2.0 : 1.0,
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              gradient: _lutPreviewGradient(preset),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(
                              bottom: 5, left: 4, right: 4),
                          child: Text(
                            preset.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? StudioTheme.amberGold
                                  : StudioTheme.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          _StudioGradeSlider(
            label: 'LUT INTENSITY',
            value: grade.lutIntensity,
            min: 0.0,
            max: 1.0,
            formattedValue: '${(grade.lutIntensity * 100).round()}%',
            onChangeStart: onIntensityDragStart,
            onChanged: onIntensityChanged,
            onChangeEnd: onIntensityDragEnd,
          ),
        ],
      ),
    );
  }

  LinearGradient _lutPreviewGradient(LutPreset preset) {
    return switch (preset) {
      LutPreset.none => const LinearGradient(
          colors: [Color(0xFF3A3F4B), Color(0xFF7B8394)],
        ),
      LutPreset.tealOrange => const LinearGradient(
          colors: [Color(0xFF006D77), Color(0xFFE29578)],
        ),
      LutPreset.kodak2383 => const LinearGradient(
          colors: [Color(0xFF283618), Color(0xFFDDA15E), Color(0xFFBC6C25)],
        ),
      LutPreset.moodyDark => const LinearGradient(
          colors: [Color(0xFF101820), Color(0xFF2C3E50)],
        ),
      LutPreset.bleachBypass => const LinearGradient(
          colors: [Color(0xFF1F2227), Color(0xFFB5BAC4)],
        ),
    };
  }
}

class _BasicLightPanel extends StatelessWidget {
  const _BasicLightPanel({
    required this.grade,
    required this.onDragStart,
    required this.onDragEnd,
    required this.onExposure,
    required this.onContrast,
    required this.onSaturation,
  });

  final ColorGradeModel grade;
  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;
  final ValueChanged<double> onExposure;
  final ValueChanged<double> onContrast;
  final ValueChanged<double> onSaturation;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StudioGradeSlider(
            label: 'EXPOSURE',
            value: grade.exposure,
            min: -2.0,
            max: 2.0,
            formattedValue:
                '${grade.exposure >= 0 ? '+' : ''}${grade.exposure.toStringAsFixed(2)} EV',
            onChangeStart: onDragStart,
            onChanged: onExposure,
            onChangeEnd: onDragEnd,
          ),
          _StudioGradeSlider(
            label: 'CONTRAST',
            value: grade.contrast,
            min: 0.5,
            max: 1.8,
            formattedValue: grade.contrast.toStringAsFixed(2),
            onChangeStart: onDragStart,
            onChanged: onContrast,
            onChangeEnd: onDragEnd,
          ),
          _StudioGradeSlider(
            label: 'SATURATION',
            value: grade.saturation,
            min: 0.0,
            max: 2.0,
            formattedValue: '${(grade.saturation * 100).round()}%',
            onChangeStart: onDragStart,
            onChanged: onSaturation,
            onChangeEnd: onDragEnd,
          ),
        ],
      ),
    );
  }
}

class _ColorWheelsPanel extends StatelessWidget {
  const _ColorWheelsPanel({
    required this.grade,
    required this.onDragStart,
    required this.onDragEnd,
    required this.onShadows,
    required this.onMidtones,
    required this.onHighlights,
    required this.onResetWheel,
  });

  final ColorGradeModel grade;
  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;
  final ValueChanged<ColorWheelValue> onShadows;
  final ValueChanged<ColorWheelValue> onMidtones;
  final ValueChanged<ColorWheelValue> onHighlights;
  final ValueChanged<int> onResetWheel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wheelSize =
            ((constraints.maxWidth - 48) / 3).clamp(74.0, 108.0).toDouble();
        return Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ColorWheelWidget(
                  title: 'SHADOWS',
                  value: grade.shadows,
                  size: wheelSize,
                  onDragStart: onDragStart,
                  onChanged: onShadows,
                  onDragEnd: onDragEnd,
                  onReset: () => onResetWheel(0),
                ),
                const SizedBox(width: 14),
                ColorWheelWidget(
                  title: 'MIDTONES',
                  value: grade.midtones,
                  size: wheelSize,
                  onDragStart: onDragStart,
                  onChanged: onMidtones,
                  onDragEnd: onDragEnd,
                  onReset: () => onResetWheel(1),
                ),
                const SizedBox(width: 14),
                ColorWheelWidget(
                  title: 'HIGHLIGHTS',
                  value: grade.highlights,
                  size: wheelSize,
                  onDragStart: onDragStart,
                  onChanged: onHighlights,
                  onDragEnd: onDragEnd,
                  onReset: () => onResetWheel(2),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HslVignettePanel extends StatelessWidget {
  const _HslVignettePanel({
    required this.grade,
    required this.onDragStart,
    required this.onDragEnd,
    required this.onHueShift,
    required this.onSelectiveSat,
    required this.onVignette,
  });

  final ColorGradeModel grade;
  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;
  final ValueChanged<double> onHueShift;
  final ValueChanged<double> onSelectiveSat;
  final ValueChanged<double> onVignette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StudioGradeSlider(
            label: 'HUE SHIFT',
            value: grade.hueShift,
            min: -0.5,
            max: 0.5,
            formattedValue: '${(grade.hueShift * 360).round()}°',
            onChangeStart: onDragStart,
            onChanged: onHueShift,
            onChangeEnd: onDragEnd,
          ),
          _StudioGradeSlider(
            label: 'SKIN / WARM SAT',
            value: grade.selectiveSaturation,
            min: -1.0,
            max: 1.0,
            formattedValue:
                '${grade.selectiveSaturation >= 0 ? '+' : ''}${(grade.selectiveSaturation * 100).round()}%',
            onChangeStart: onDragStart,
            onChanged: onSelectiveSat,
            onChangeEnd: onDragEnd,
          ),
          _StudioGradeSlider(
            label: 'VIGNETTE',
            value: grade.vignette,
            min: 0.0,
            max: 1.0,
            formattedValue: '${(grade.vignette * 100).round()}%',
            onChangeStart: onDragStart,
            onChanged: onVignette,
            onChangeEnd: onDragEnd,
          ),
        ],
      ),
    );
  }
}

class _StudioGradeSlider extends StatelessWidget {
  const _StudioGradeSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.formattedValue,
    required this.onChangeStart,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String formattedValue;
  final VoidCallback onChangeStart;
  final ValueChanged<double> onChanged;
  final VoidCallback onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 102,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: StudioTheme.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChangeStart: (_) => onChangeStart(),
            onChanged: onChanged,
            onChangeEnd: (_) => onChangeEnd(),
          ),
        ),
        SizedBox(
          width: 62,
          child: Text(
            formattedValue,
            textAlign: TextAlign.right,
            style: StudioTheme.tabularMono.copyWith(
              fontSize: 11,
              color: StudioTheme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
