import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/features/settings/presentation/settings_row.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_m3shapes/flutter_m3shapes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/app_theme.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';
import 'package:pulse_flutter/widgets/settings/custom_color_picker_sheet.dart';

/// The fast page of the appearance settings: theme, accent and text scale —
/// everything a user touches week to week. The deep accent controls (system
/// colours, palette style, HEX) live on the accent sub-screen and the corner
/// radii on the shape sub-screen; both open from here.
class SettingsAppearanceScreen extends StatelessWidget {
  const SettingsAppearanceScreen({this.isEmbedded = false, super.key});

  final bool isEmbedded;

  @override
  Widget build(BuildContext context) {
    return _AppearanceScreen(isEmbedded: isEmbedded);
  }
}

class _PaletteEntry {
  const _PaletteEntry(this.color, this.getName);
  final Color color;
  final String Function(AppLocalizations l10n) getName;
}

final _palettes = <_PaletteEntry>[
  _PaletteEntry(const Color(0xFF6750A4), (l) => l.appearanceLabelAmethyst),
  _PaletteEntry(const Color(0xFF006C5B), (l) => l.appearanceLabelLagoon),
  _PaletteEntry(const Color(0xFF4C662B), (l) => l.appearanceLabelMeadow),
  _PaletteEntry(const Color(0xFFB3261E), (l) => l.appearanceLabelEmber),
  _PaletteEntry(const Color(0xFF9C27B0), (l) => l.appearanceLabelOrchid),
  _PaletteEntry(const Color(0xFF475569), (l) => l.appearanceLabelSlate),
  _PaletteEntry(const Color(0xFF006874), (l) => l.appearanceLabelSky),
  _PaletteEntry(const Color(0xFF984061), (l) => l.appearanceLabelRose),
];

final _appearanceThemeProvider = Provider.autoDispose
    .family<ThemeData, Brightness>((ref, brightness) {
      final VisualThemeSettings visual = ref.watch(
        uiSettingsProvider.select((UiSettingsState s) => s.visualTheme),
      );
      return AppTheme.themed(visual, brightness);
    });

class _AppearanceScreen extends ConsumerWidget {
  const _AppearanceScreen({this.isEmbedded = false});

  final bool isEmbedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final VisualThemeSettings visualTheme = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.visualTheme),
    );
    final bool useSystemDynamic = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.useSystemDynamic),
    );
    final ThemeMode themeMode = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.themeMode),
    );
    final Color seedColor = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.seedColor),
    );
    final AppFontScale fontScale = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.fontScale),
    );
    final PaletteStyle paletteStyle = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.paletteStyle),
    );

    final Brightness brightness = switch (themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };

    return DynamicColorBuilder(
      // dynamic_color 1.x still uses package:flutter/material.dart types; only
      // the seed Color crosses into the material_ui theme.
      builder: (lightDynamic, darkDynamic) {
        final Color? dynamicSeed = brightness == Brightness.light
            ? lightDynamic?.primary
            : darkDynamic?.primary;
        final ThemeData targetTheme = useSystemDynamic
            ? AppTheme.themed(
                visualTheme,
                brightness,
                dynamicSeed: dynamicSeed,
              )
            : ref.watch(_appearanceThemeProvider(brightness));

        return AnimatedTheme(
          data: targetTheme,
          duration: context.reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 580),
          curve: M3SpringCurves.expressiveStandard,
          child: Builder(
            builder: (animatedContext) => _buildContent(
              animatedContext,
              ref,
              Theme.of(animatedContext).colorScheme,
              targetScheme: targetTheme.colorScheme,
              themeMode: themeMode,
              seedColor: seedColor,
              fontScale: fontScale,
              paletteStyle: paletteStyle,
              useSystemDynamic: useSystemDynamic,
              dynamicSeed: dynamicSeed,
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    ColorScheme scheme, {
    required ColorScheme targetScheme,
    required ThemeMode themeMode,
    required Color seedColor,
    required AppFontScale fontScale,
    required PaletteStyle paletteStyle,
    required bool useSystemDynamic,
    required Color? dynamicSeed,
  }) {
    final AppLocalizations l10n = context.l10n;
    final String modeLabel = switch (themeMode) {
      ThemeMode.system => '${l10n.appearanceThemeMode} · ${l10n.commonSystem}',
      ThemeMode.light => '${l10n.appearanceThemeMode} · ${l10n.appearanceLabelLight}',
      ThemeMode.dark => '${l10n.appearanceThemeMode} · ${l10n.appearanceLabelDark}',
    };
    final String paletteLabel = switch (paletteStyle) {
      PaletteStyle.expressive => l10n.appearancePaletteExpressive,
      PaletteStyle.vibrant => l10n.appearancePaletteVibrant,
      PaletteStyle.content => l10n.appearancePaletteContent,
      PaletteStyle.calm => l10n.appearancePaletteCalm,
      PaletteStyle.mono => l10n.appearancePaletteMono,
    };
    final String styleLabel = useSystemDynamic
        ? '${l10n.appearanceSystemColors} · $paletteLabel'
        : paletteLabel;

    final bool customSelected =
        !useSystemDynamic &&
        !_palettes.any((p) => p.color.toARGB32() == seedColor.toARGB32());
    final Color effectiveSeed = useSystemDynamic
        ? (dynamicSeed ?? seedColor)
        : seedColor;

    final Widget themeCard = _ThemeModeSelectorCard(
      currentMode: themeMode,
      onSelectMode: (ThemeMode newMode, Offset tapOffset) {
        if (newMode == themeMode) return;
        _revealChange(
          context,
          tapOffset,
          () => ref.read(uiSettingsProvider.notifier).setThemeMode(newMode),
        );
      },
    );

    final Widget accentSection = SettingsSection(
      title: context.l10n.appearanceAccentPalette,
      subtitle: context.l10n.appearanceAccentPaletteSubtitle,
      accentIcon: Icons.palette_rounded,
      children: [
        if (dynamicSeed != null)
          SettingsAnchor(
            id: 'appearance.color.source',
            child: SettingsListItem.toggle(
              icon: Icons.wallpaper_rounded,
              title: context.l10n.appearanceSystemColors,
              subtitle: context.l10n.appearanceSystemColorsSubtitle,
              value: useSystemDynamic,
              onChanged: (bool value) => ref
                  .read(uiSettingsProvider.notifier)
                  .setUseSystemDynamic(value),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: _PaletteGrid(
            choices: [
              for (final entry in _palettes)
                _PaletteChoice(
                  key: ValueKey<String>(
                    'appearance-palette-${entry.color.toARGB32()}',
                  ),
                  scheme: scheme,
                  seedColor: entry.color,
                  paletteStyle: paletteStyle,
                  label: entry.getName(context.l10n),
                  selected:
                      !useSystemDynamic &&
                      seedColor.toARGB32() == entry.color.toARGB32(),
                  onTap: (Offset origin) {
                    if (!useSystemDynamic &&
                        seedColor.toARGB32() == entry.color.toARGB32()) {
                      return;
                    }
                    HapticService.selection();
                    _revealChange(
                      context,
                      origin,
                      () => ref
                          .read(uiSettingsProvider.notifier)
                          .setSeedColor(entry.color),
                    );
                  },
                ),
              _PaletteChoice(
                key: const ValueKey<String>('appearance-palette-custom'),
                scheme: scheme,
                seedColor: seedColor,
                paletteStyle: paletteStyle,
                label: context.l10n.appearanceCustomColor,
                selected: customSelected,
                custom: true,
                onTap: (_) => _openCustomColorPicker(context, ref, seedColor),
              ),
            ],
          ),
        ),
      ],
    );

    final Widget paletteStyleSection = _PaletteStyleSelectorTile(
      currentStyle: paletteStyle,
      seedColor: effectiveSeed,
      brightness: scheme.brightness,
      onChanged: (PaletteStyle style) {
        ref.read(uiSettingsProvider.notifier).setPaletteStyle(style);
      },
    );

    final Widget textSection = SettingsSection(
      title: context.l10n.settingsV2TextShape,
      accentIcon: Icons.format_size_rounded,
      children: [
        SettingsAnchor(
          id: 'appearance.font.scale',
          child: _FontScaleSliderTile(
            currentScale: fontScale,
            onChanged: (AppFontScale scale) {
              ref.read(uiSettingsProvider.notifier).setFontScale(scale);
            },
          ),
        ),
        SettingsAnchor(
          id: 'ui_corner_radius',
          child: SettingsListItem.nav(
            icon: Icons.rounded_corner_rounded,
            title: context.l10n.appearanceShapeAndCorners,
            subtitle: context.l10n.settingsV2GeometryHint,
            onTap: () => openSettingsPage(context, '/settings/appearance/shape'),
          ),
        ),
      ],
    );

    return SettingsShell(
      title: context.l10n.settingsV2Appearance,
      isEmbedded: isEmbedded,
      hero: SettingsThemeMeshHero(
        modeLabel: modeLabel,
        styleLabel: styleLabel,
        isDynamic: useSystemDynamic,
        targetScheme: targetScheme,
      ),
      children: [
        themeCard,
        accentSection,
        paletteStyleSection,
        textSection,
      ],
    );
  }

  // Smoothly interpolate theme, surfaces, and OKLab mesh colors in lockstep
  // instead of cutting across the screen with a sharp snapshot cutout.
  void _revealChange(BuildContext context, Offset origin, VoidCallback apply) {
    apply();
  }

  void _openCustomColorPicker(
    BuildContext context,
    WidgetRef ref,
    Color initialColor,
  ) {
    AppModal.showSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) {
        return CustomColorPickerSheet(
          initialColor: initialColor,
          onApplyColor: (Color color) {
            if (!context.mounted) return;
            ref.read(uiSettingsProvider.notifier).setSeedColor(color);
          },
        );
      },
    );
  }
}

/// Every accent at once. The pager showed three and hid the rest behind a
/// swipe that the code itself admitted was hard to discover; a grid shows the
/// whole palette in one look and still fits a 320 dp window at 200 % text,
/// because the labels live in the tooltips.
class _PaletteGrid extends StatelessWidget {
  const _PaletteGrid({required this.choices});

  final List<_PaletteChoice> choices;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final double available = constraints.maxWidth;
      int columns = (available / 58).floor().clamp(3, 9);
      // 9 items (8 presets + custom) in 4 columns leaves a lone '+' on row 3;
      // drop to 3x3 on narrow panes and 5+4 on standard phones.
      if (columns == 4) {
        columns = 3;
      }
      final double spacing = (columns == 5 && available < 340)
          ? AppSpacing.sm
          : AppSpacing.md;
      // Each swatch carries a 3 dp ring on every side, so the cell has to
      // give that back before the tile is sized; otherwise a full row would
      // wrap one tile onto a second line.
      final double cell = (available - spacing * (columns - 1)) / columns;
      final double size = (cell - 6).clamp(42.0, 58.0);
      return Wrap(
        key: const ValueKey('appearance-palette-strip'),
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final choice in choices) choice.copyWithSize(size),
        ],
      );
    },
  );
}

class _PaletteChoice extends StatefulWidget {
  const _PaletteChoice({
    required this.scheme,
    required this.seedColor,
    required this.paletteStyle,
    required this.label,
    required this.selected,
    required this.onTap,
    this.custom = false,
    this.size = 56,
    super.key,
  });

  final ColorScheme scheme;
  final Color seedColor;
  final PaletteStyle paletteStyle;
  final String label;
  final bool selected;
  final bool custom;
  final double size;

  /// Called with the centre of the swatch in screen coordinates.
  final ValueChanged<Offset> onTap;

  _PaletteChoice copyWithSize(double size) => _PaletteChoice(
    key: key,
    scheme: scheme,
    seedColor: seedColor,
    paletteStyle: paletteStyle,
    label: label,
    selected: selected,
    custom: custom,
    onTap: onTap,
    size: size,
  );

  @override
  State<_PaletteChoice> createState() => _PaletteChoiceState();
}

class _PaletteChoiceState extends State<_PaletteChoice> {
  late ColorScheme preview;
  ColorScheme get scheme => widget.scheme;
  String get label => widget.label;
  bool get selected => widget.selected;
  bool get custom => widget.custom;

  void onTap() {
    final box = context.findRenderObject() as RenderBox?;
    widget.onTap(
      box != null && box.hasSize
          ? box.localToGlobal(box.size.center(Offset.zero))
          : Offset.zero,
    );
  }

  void _updatePreview() {
    preview = ColorScheme.fromSeed(
      seedColor: widget.seedColor,
      brightness: widget.scheme.brightness,
      dynamicSchemeVariant: widget.paletteStyle.variant,
    );
  }

  @override
  void initState() {
    super.initState();
    _updatePreview();
  }

  @override
  void didUpdateWidget(covariant _PaletteChoice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seedColor != widget.seedColor ||
        oldWidget.scheme.brightness != widget.scheme.brightness ||
        oldWidget.paletteStyle != widget.paletteStyle) {
      _updatePreview();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color fill = custom ? scheme.surfaceContainerHigh : preview.primary;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: PressableSurface(
              onTap: onTap,
              // The reveal already answers the tap; a second click would double it.
              playFeedback: false,
              borderRadius: AppRadii.of(context).lgRadius,
              color: Colors.transparent,
              child: AnimatedContainer(
            duration: context.motionDuration(M3Durations.effectsFast),
            curve: M3SpringCurves.effectsFast,
            padding: const EdgeInsets.all(3),
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: AppRadii.of(context).lgRadius,
                side: BorderSide(
                  color: selected
                      ? scheme.primary
                      : custom
                      ? scheme.outlineVariant
                      : Colors.transparent,
                  width: selected ? 2 : 1,
                ),
              ),
            ),
            child: SizedBox.square(
              dimension: widget.size,
              child: M3Container(
                Shapes.square,
                width: widget.size,
                height: widget.size,
                color: fill,
                child: custom
                  ? Center(
                      child: Icon(
                        selected ? Icons.check_rounded : Icons.add_rounded,
                        size: widget.size * .4,
                        color: custom && selected
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        // Four roles of the palette: enough to tell two
                        // variants of the same seed apart at a glance.
                        Column(
                          children: <Widget>[
                            Expanded(
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: ColoredBox(
                                      color: preview.primary,
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                  Expanded(
                                    child: ColoredBox(
                                      color: preview.tertiaryContainer,
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: ColoredBox(
                                      color: preview.secondaryContainer,
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                  Expanded(
                                    child: ColoredBox(
                                      color: preview.primaryContainer,
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (selected)
                          Center(
                            child: DecoratedBox(
                              decoration: ShapeDecoration(
                                color: scheme.surfaceContainerLowest,
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.check_rounded,
                                  size: widget.size * .28,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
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

/// Theme choices share the connected settings group instead of a nested card.
class _ThemeModeSelectorCard extends StatelessWidget {
  const _ThemeModeSelectorCard({
    required this.currentMode,
    required this.onSelectMode,
  });
  final ThemeMode currentMode;
  final void Function(ThemeMode mode, Offset tapOffset) onSelectMode;

  @override
  Widget build(BuildContext context) => SettingsSection(
    title: context.l10n.appearanceThemeMode,
    accentIcon: Icons.contrast_rounded,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Builder(
          builder: (choiceContext) => SettingsChoiceButtons<ThemeMode>(
            equalWidth: true,
            segments: [
              ButtonSegment<ThemeMode>(
                value: ThemeMode.system,
                icon: const Icon(Icons.brightness_auto_rounded),
                label: Text(context.l10n.commonSystem),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.light,
                icon: const Icon(Icons.light_mode_rounded),
                label: Text(context.l10n.appearanceLabelLight),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.dark,
                icon: const Icon(Icons.dark_mode_rounded),
                label: Text(context.l10n.appearanceLabelDark),
              ),
            ],
            selected: {currentMode},
            onSelectionChanged: (selection) {
              final box = choiceContext.findRenderObject() as RenderBox?;
              final offset = box != null && box.hasSize
                  ? box.localToGlobal(box.size.center(Offset.zero))
                  : Offset.zero;
              onSelectMode(selection.first, offset);
            },
          ),
        ),
      ),
    ],
  );
}

class _FontScaleSliderTile extends StatelessWidget {
  const _FontScaleSliderTile({
    required this.currentScale,
    required this.onChanged,
  });
  final AppFontScale currentScale;
  final ValueChanged<AppFontScale> onChanged;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SettingsListItem.value(
        icon: Icons.format_size_rounded,
        title: context.l10n.appearanceTextScale,
        subtitle: context.l10n.appearanceTextScaleDesc,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: SettingsChoiceButtons<AppFontScale>(
          segments: [
            for (final scale in AppFontScale.values)
              ButtonSegment<AppFontScale>(
                value: scale,
                label: Text('${(scale.scale * 100).round()}%'),
              ),
          ],
          selected: {currentScale},
          onSelectionChanged: (selected) => onChanged(selected.first),
        ),
      ),
    ],
  );
}

class _PaletteStyleSelectorTile extends StatelessWidget {
  const _PaletteStyleSelectorTile({
    required this.currentStyle,
    required this.seedColor,
    required this.brightness,
    required this.onChanged,
  });

  final PaletteStyle currentStyle;
  final Color seedColor;
  final Brightness brightness;
  final ValueChanged<PaletteStyle> onChanged;

  String _labelFor(BuildContext context, PaletteStyle style) => switch (style) {
    PaletteStyle.expressive => context.l10n.appearancePaletteExpressive,
    PaletteStyle.vibrant => context.l10n.appearancePaletteVibrant,
    PaletteStyle.content => context.l10n.appearancePaletteContent,
    PaletteStyle.calm => context.l10n.appearancePaletteCalm,
    PaletteStyle.mono => context.l10n.appearancePaletteMono,
  };

  @override
  Widget build(BuildContext context) => SettingsSection(
    title: context.l10n.appearancePaletteStyle,
    subtitle: context.l10n.appearancePaletteStyleDesc,
    accentIcon: Icons.palette_outlined,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: SettingsChoiceButtons<PaletteStyle>(
          segments: [
            for (final style in PaletteStyle.values)
              ButtonSegment<PaletteStyle>(
                value: style,
                icon: _PaletteStyleSwatch(
                  seedColor: seedColor,
                  style: style,
                  brightness: brightness,
                ),
                label: Text(_labelFor(context, style)),
              ),
          ],
          selected: {currentStyle},
          onSelectionChanged: (selected) => onChanged(selected.first),
        ),
      ),
    ],
  );
}

class _PaletteStyleSwatch extends StatelessWidget {
  const _PaletteStyleSwatch({
    required this.seedColor,
    required this.style,
    required this.brightness,
  });

  final Color seedColor;
  final PaletteStyle style;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final ColorScheme preview = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
      dynamicSchemeVariant: style.variant,
    );
    return SizedBox(
      width: 18,
      height: 12,
      child: ClipRRect(
        borderRadius: AppRadii.xsRadius,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: AppRadii.xsRadius,
              side: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: .6),
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: ColoredBox(
                  color: preview.primary,
                  child: const SizedBox.expand(),
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: preview.primaryContainer,
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
