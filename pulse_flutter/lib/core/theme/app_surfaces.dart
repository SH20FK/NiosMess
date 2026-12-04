import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

/// Tinted neutral app chrome derived from the active HCT seed hue.
///
/// Depth here is tonal only: shadows, surface tint and blurs are banned (see
/// AGENTS.md), so the `surfaceContainer` ladder carries every level of
/// elevation with at least 3 L* between consecutive container steps while
/// preserving subtle HCT warmth/coolness (`chroma: 5.0`).
abstract final class AppSurfaces {
  static Color background(Brightness brightness) =>
      brightness == Brightness.dark
      ? const Color(0xFF101412)
      : const Color(0xFFF7FAF8);

  static Color of(BuildContext context) =>
      Theme.of(context).colorScheme.surface;

  static ColorScheme neutralize(ColorScheme scheme) {
    final bool dark = scheme.brightness == Brightness.dark;
    final double hue = Hct.fromInt(scheme.primary.toARGB32()).hue;
    final TonalPalette neutral = TonalPalette.of(hue, 5.0);

    Color tone(int value) => Color(neutral.get(value));

    return scheme.copyWith(
      surface: tone(dark ? 6 : 98),
      surfaceDim: tone(dark ? 4 : 88),
      surfaceBright: tone(dark ? 26 : 100),
      surfaceContainerLowest: tone(dark ? 4 : 100),
      surfaceContainerLow: tone(dark ? 10 : 95),
      surfaceContainer: tone(dark ? 13 : 92),
      surfaceContainerHigh: tone(dark ? 17 : 88),
      surfaceContainerHighest: tone(dark ? 22 : 84),
      onSurface: tone(dark ? 92 : 11),
      onSurfaceVariant: tone(dark ? 74 : 35),
      outline: tone(dark ? 54 : 48),
      outlineVariant: tone(dark ? 24 : 80),
      inverseSurface: tone(dark ? 92 : 18),
      onInverseSurface: tone(dark ? 18 : 94),
    );
  }
}
