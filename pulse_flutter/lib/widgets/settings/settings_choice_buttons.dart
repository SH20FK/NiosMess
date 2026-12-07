import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/sound/app_sound.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/motion/m3_selection_motion.dart';

/// Single-choice M3 controls that keep labels intact at large text sizes.
///
/// The segments are pills of one button group: the group's track tone is
/// [ColorScheme.surfaceContainerHigh], the answer in force is a filled
/// [ColorScheme.secondaryContainer] pill, and the selection lands with the
/// fast spatial spring ([M3SelectionMotion]) instead of a hard swap. The
/// answer to a pick (tick, sound and haptic click) lives here, so every screen
/// that offers a choice sounds and feels the same.
class SettingsChoiceButtons<T> extends ConsumerWidget {
  const SettingsChoiceButtons({
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
    this.showSelectedIcon = true,
    this.equalWidth = false,
    super.key,
  });
  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;
  final bool showSelectedIcon;
  final bool equalWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    void handlePick(T value) {
      // Tapping the answer that is already chosen changes nothing,
      // so it stays quiet.
      if (!selected.contains(value)) {
        ref.read(appSoundProvider).playUiTick();
        if (ref.read(uiSettingsProvider).haptics) {
          HapticService.selection();
        }
      }
      onSelectionChanged!({value});
    }

    if (equalWidth) {
      return Material(
        type: MaterialType.transparency,
        child: Row(
          children: [
            for (var index = 0; index < segments.length; index++) ...[
              if (index > 0) const SizedBox(width: 6),
              Expanded(
                child: _EqualChoicePill(
                  segment: segments[index],
                  scheme: scheme,
                  text: text,
                  isSelected: selected.contains(segments[index].value),
                  showSelectedIcon: showSelectedIcon,
                  enabled:
                      segments[index].enabled && onSelectionChanged != null,
                  onPick: () => handlePick(segments[index].value),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final segment in segments)
            _ChoicePill(
              segment: segment,
              scheme: scheme,
              text: text,
              isSelected: selected.contains(segment.value),
              showSelectedIcon: showSelectedIcon,
              enabled: segment.enabled && onSelectionChanged != null,
              onPick: () => handlePick(segment.value),
            ),
        ],
      ),
    );
  }
}

class _EqualChoicePill<T> extends StatelessWidget {
  const _EqualChoicePill({
    required this.segment,
    required this.scheme,
    required this.text,
    required this.isSelected,
    required this.showSelectedIcon,
    required this.enabled,
    required this.onPick,
  });

  final ButtonSegment<T> segment;
  final ColorScheme scheme;
  final TextTheme text;
  final bool isSelected;
  final bool showSelectedIcon;
  final bool enabled;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final Color ink = isSelected
        ? scheme.onSecondaryContainer
        : enabled
        ? scheme.onSurfaceVariant
        : scheme.onSurface.withValues(alpha: .38);
    final Widget? icon =
        segment.icon ??
        (showSelectedIcon && isSelected
            ? const Icon(Icons.check_rounded, size: 16)
            : null);

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: enabled,
      child: Tooltip(
        message: segment.tooltip ?? '',
        child: M3SelectionMotion(
          selected: isSelected,
          child: InkWell(
            onTap: enabled ? onPick : null,
            customBorder: const StadiumBorder(),
            child: AnimatedContainer(
              duration: context.motionDuration(M3Durations.effectsFast),
              curve: M3SpringCurves.effectsFast,
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.sm,
              ),
              decoration: ShapeDecoration(
                color: isSelected
                    ? scheme.secondaryContainer
                    : scheme.surfaceContainerHigh,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: isSelected
                        ? scheme.secondaryContainer
                        : scheme.outlineVariant.withValues(alpha: .55),
                  ),
                ),
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        IconTheme(
                          data: IconThemeData(color: ink, size: 17),
                          child: icon,
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (segment.label != null)
                        DefaultTextStyle(
                          maxLines: 1,
                          softWrap: false,
                          style: (text.labelLarge ?? const TextStyle()).copyWith(
                            color: ink,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                          child: segment.label!,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One pill of the group. Kept a Material [ChoiceChip] on purpose: the chip
/// already owns the single-choice semantics, the large-text label metrics and
/// the tap target, and every screen that offers a choice is built on it. What
/// changes here is the shape (a stadium pill), the tonal pair of the group,
/// and the spring that carries the selection.
class _ChoicePill<T> extends StatelessWidget {
  const _ChoicePill({
    required this.segment,
    required this.scheme,
    required this.text,
    required this.isSelected,
    required this.showSelectedIcon,
    required this.enabled,
    required this.onPick,
  });

  final ButtonSegment<T> segment;
  final ColorScheme scheme;
  final TextTheme text;
  final bool isSelected;
  final bool showSelectedIcon;
  final bool enabled;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final Color ink = isSelected
        ? scheme.onSecondaryContainer
        : enabled
        ? scheme.onSurfaceVariant
        : scheme.onSurface.withValues(alpha: .38);
    return M3SelectionMotion(
      selected: isSelected,
      child: ChoiceChip(
        label: segment.label ?? const SizedBox.shrink(),
        avatar: segment.icon,
        tooltip: segment.tooltip,
        selected: isSelected,
        // Chip checkmarks paint in the avatar slot. Preserve semantic icons
        // (language/location/etc.); their selected tonal fill is sufficient.
        showCheckmark: showSelectedIcon && segment.icon == null,
        shape: const StadiumBorder(),
        side: BorderSide(
          color: isSelected
              ? scheme.secondaryContainer
              : scheme.outlineVariant.withValues(alpha: .55),
        ),
        backgroundColor: scheme.surfaceContainerHigh,
        selectedColor: scheme.secondaryContainer,
        labelStyle: text.labelLarge?.copyWith(
          color: ink,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
        ),
        iconTheme: IconThemeData(color: ink, size: 18),
        checkmarkColor: scheme.onSecondaryContainer,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onSelected: !enabled ? null : (_) => onPick(),
      ),
    );
  }
}
