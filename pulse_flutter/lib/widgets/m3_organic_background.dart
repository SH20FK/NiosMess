import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/theme/app_surfaces.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/circular_theme_reveal.dart';
import 'package:pulse_flutter/widgets/effects/ethereal_ripple_mesh.dart';

class M3OrganicBackground extends ConsumerWidget {
  const M3OrganicBackground({
    super.key,
    required this.child,
    this.showBackButton = false,
    this.showThemeToggle = true,
    this.onBack,
    this.contentMaxWidth = 560,
    this.useLiveCanvas = false,
    this.canvasSpeed = 1.0,
    this.canvasEnergy = 0.0,
    this.canvasErrorMood = false,
    this.fullBleedContent = false,
  });

  final Widget child;
  final bool showBackButton;
  final bool showThemeToggle;
  final VoidCallback? onBack;
  final double contentMaxWidth;
  final bool useLiveCanvas;
  final double canvasSpeed;
  final double canvasEnergy;
  final bool canvasErrorMood;
  final bool fullBleedContent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = scheme.brightness == Brightness.dark;
    final topPadding = MediaQuery.paddingOf(context).top;

    final Widget scaffold = Scaffold(
      backgroundColor: AppSurfaces.of(context),
      body: Stack(
        children: [
          if (useLiveCanvas)
            Positioned.fill(
              child: EtherealRippleMesh(
                scheme: scheme,
                calmSurfaceMode: true,
                haze: 0.88,
                grain: 0.42,
                speed: canvasSpeed,
                energy: canvasEnergy,
                errorMood: canvasErrorMood,
              ),
            ),

          // Child Content
          Positioned.fill(
            child: fullBleedContent
                ? child
                : LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      final bool isDesktop = constraints.maxWidth >= 840;
                      if (!isDesktop) {
                        return child;
                      }
                      return Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: contentMaxWidth),
                          child: child,
                        ),
                      );
                    },
                  ),
          ),

          // ── Top Header Actions (Back & Theme Toggle) ──────────────────
          if (showBackButton || showThemeToggle)
            Positioned(
              top: topPadding + 8,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (showBackButton)
                    _TopIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: context.l10n.commonBack,
                      scheme: scheme,
                      onTap: () {
                        HapticService.tap();
                        if (onBack != null) {
                          onBack!();
                        } else if (Navigator.canPop(context)) {
                          Navigator.of(context).pop();
                        }
                      },
                    )
                  else
                    const SizedBox(width: 48),

                  if (showThemeToggle)
                    Builder(
                      builder: (BuildContext btnContext) {
                        final ThemeMode currentMode = ref.watch(
                          uiSettingsProvider.select((s) => s.themeMode),
                        );
                        final (
                          IconData modeIcon,
                          ThemeMode nextMode,
                          String tooltip,
                        ) = switch (currentMode) {
                          ThemeMode.system => (
                            Icons.brightness_auto_rounded,
                            ThemeMode.light,
                            context.l10n.themeModeSystem,
                          ),
                          ThemeMode.light => (
                            Icons.light_mode_rounded,
                            ThemeMode.dark,
                            context.l10n.themeModeLight,
                          ),
                          ThemeMode.dark => (
                            Icons.dark_mode_rounded,
                            ThemeMode.system,
                            context.l10n.themeModeDark,
                          ),
                        };

                        return _TopIconButton(
                          icon: modeIcon,
                          tooltip: tooltip,
                          scheme: scheme,
                          onTap: () {
                            final switcher = CircularThemeSwitcher.maybeOf(
                              btnContext,
                            );
                            if (switcher != null) {
                              final RenderBox? box =
                                  btnContext.findRenderObject() as RenderBox?;
                              final Offset? offset = box != null && box.hasSize
                                  ? box.localToGlobal(
                                      box.size.center(Offset.zero),
                                    )
                                  : null;
                              switcher.toggleTheme(
                                () => ref
                                    .read(uiSettingsProvider.notifier)
                                    .setThemeMode(nextMode),
                                tapOffset: offset,
                              );
                            } else {
                              HapticService.tap();
                              ref
                                  .read(uiSettingsProvider.notifier)
                                  .setThemeMode(nextMode);
                            }
                          },
                        );
                      },
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
        ],
      ),
    );

    if (!useLiveCanvas) return scaffold;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: scaffold,
    );
  }
}

class _TopIconButton extends StatelessWidget {
  const _TopIconButton({
    required this.icon,
    required this.scheme,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final ColorScheme scheme;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: scheme.onSurface,
      ),
      icon: Icon(icon, size: 20),
    );
  }
}
